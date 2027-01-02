from fastapi import FastAPI, WebSocket, WebSocketDisconnect
from google.cloud import firestore
import firebase_admin
import json
import random
from firebase_admin import initialize_app

if not firebase_admin._apps:
    initialize_app()

app = FastAPI()
db = firestore.Client(database="oligarch-firestore-db")


class ConnectionManager:
    def __init__(self):
        self.active_games: dict[str, dict[str, WebSocket]] = {}

    async def connect(self, websocket: WebSocket, gameId: str, playerId: str):
        await websocket.accept()
        if gameId not in self.active_games:
            self.active_games[gameId] = {}

        self.active_games[gameId][playerId] = websocket

    def disconnect(self, gameId: str, playerId: str):
        if gameId in self.active_games and playerId in self.active_games[gameId]:
            del self.active_games[gameId][playerId]

            if not self.active_games[gameId]:
                del self.active_games[gameId]

    async def broadcast_to_game(self, message: dict, gameId: str, statusCode: int):
        if gameId in self.active_games:
            for connection in self.active_games[gameId].values():
                message["statusCode"] = statusCode
                await connection.send_json(message)

    async def send_msg_to_user(self, message: dict, gameId: str, targetPlayerId: str, statusCode: int):
        if gameId in self.active_games and targetPlayerId in self.active_games[gameId]:
            connection = self.active_games[gameId][targetPlayerId]
            await connection.send_json({**message, "statusCode": statusCode})


manager = ConnectionManager()


@app.websocket("/ws/{gameId}/{playerId}")
async def websocket_endpoint(websocket: WebSocket, gameId: str, playerId: str):
    await manager.connect(websocket, gameId, playerId)

    docPlayer = db.collection(gameId).document("players")
    docGameDetails = db.collection(gameId).document("gameDetails")
    docProperty = db.collection(gameId).document("properties")
    docProperty.set({}, merge=True)

    try:
        while True:
            data = await websocket.receive_json()
            action = data.get("action")
            
            print(data)

            match action:
                case "startGame":
                    playersIds = list(docPlayer.get().to_dict().keys())
                    #random.shuffle(playersIds)
                    print(playersIds)

                    for index in range(len(playersIds)):
                        docPlayer.update(
                            {f"{index+1}.playerTurn": int(playersIds[index])}
                        )

                    docGameDetails.set(
                        {
                            "playerOrder": playersIds,
                            "turn": 0,
                            "cashPool": 0,
                            "activeTradesPlayers": [],
                        }
                    )

                    await manager.broadcast_to_game(
                        {"event": "gameStarted", "data": playersIds},
                        gameId, 201
                    )

                case "rolledDice":
                    oldPosition = (data.get("oldPosition"))
                    newPosition = data.get("newPosition")

                    # playerTurn = docPlayer.get().to_dict().get(str(playerId), {}).get("playerTurn")
                    # playerOrder = docGameDetails.get().to_dict().get("playerOrder", [])

                    docPlayer.update({f"{playerId}.position": newPosition})

                    await manager.broadcast_to_game(
                        {
                            "event": "diceRollCompleted",
                            "data": [playerId, newPosition, oldPosition]
                        },
                        gameId, 202
                    )

                case "buyProperty":
                    propertyId = str(data.get("propertyId"))
                    propertyData = data.get("propertyData")

                    #Properties Datebase Updates

                    docProperty.update({propertyId: propertyData})

                    #Player Datebase Updates
                    currentPlayerDict = docPlayer.get().to_dict().get(str(playerId), {})

                    playerPropertiesOwnership = currentPlayerDict.get("propertiesOwnershipShares")
                    playerPropertiesOwnership[propertyId] = 100

                    playerCash = currentPlayerDict.get("cash")
                    playerCash = playerCash-propertyData["price"]

                    playerPropertiesVoter = currentPlayerDict.get("propertiesVoterShares")
                    playerPropertiesVoter[propertyId] = 100

                    docPlayer.update({f"{playerId}.propertiesOwnershipShares": playerPropertiesOwnership})
                    docPlayer.update({f"{playerId}.propertiesVoterShares": playerPropertiesVoter})
                    docPlayer.update({f"{playerId}.cash": playerCash})


                    await manager.broadcast_to_game(
                        {
                            "event": "PropertyBought",
                            "data": [playerId, propertyId],
                        },
                        gameId, 203
                    )

                case "payTax":
                    taxPaid = data.get("taxPaid")
                    cashPool = data.get("cashPool")
                    currentPlayerDict = docPlayer.get().to_dict().get(str(playerId), {})

                    docPlayer.update({f"{playerId}.cash": currentPlayerDict.get("cash")-taxPaid})
                    docPlayer.update({f"{playerId}.netWorth": currentPlayerDict.get("netWorth")-taxPaid})
                    docGameDetails.update({f"cashPool": cashPool})

                case "cashPoolCollected":
                    cashPool = data.get("cashPool")
                    currentPlayerDict = docPlayer.get().to_dict().get(str(playerId), {})

                    docPlayer.update({f"{playerId}.cash": currentPlayerDict.get("cash")+cashPool})
                    docPlayer.update({f"{playerId}.netWorth": currentPlayerDict.get("netWorth")+cashPool})
                    docGameDetails.update({f"cashPool": 0})

                case "goCollected":
                    currentPlayerDict = docPlayer.get().to_dict().get(str(playerId), {})
                    
                    docPlayer.update({f"{playerId}.cash": currentPlayerDict.get("cash")+200})
                    docPlayer.update({f"{playerId}.netWorth": currentPlayerDict.get("netWorth")+200})

                case "sendMsg":
                    targetPlayerId = str(data.get("targetPlayerId"))
                    statusCode = data.get("statusCode")
                    msg = dict(data.get("msg") or {})
                    msg["playerId"] = playerId
                    print(f"Relaying status {statusCode} from Player {playerId} to Player {targetPlayerId}")
                    await manager.send_msg_to_user(msg, gameId, targetPlayerId, statusCode)

                case "tradeAccepted":
                    targetPlayerId = str(data.get("targetPlayer"))
                    print(f"Trade Accepted by Player {playerId}")
                    game_details = docGameDetails.get().to_dict() or {}
                    currentPlayersActiveTrades = list(
                        game_details.get("activeTradesPlayers", [])
                    )
                    if targetPlayerId not in currentPlayersActiveTrades:
                        currentPlayersActiveTrades.append(targetPlayerId)
                    if playerId not in currentPlayersActiveTrades:
                        currentPlayersActiveTrades.append(playerId)
                    docGameDetails.update(
                        {"activeTradesPlayers": currentPlayersActiveTrades}
                    )
                    await manager.send_msg_to_user(
                        {"playerId": playerId, "TradeAccepted": True},
                        gameId,
                        targetPlayerId,
                        205,
                    )

                case "finaliseTrade":
                    targetPlayerId = str(data.get("targetPlayerId"))
                    tradeAccepted = bool(data.get("tradeAccepted", False))

                    if tradeAccepted:
                        players_snapshot = docPlayer.get().to_dict() or {}
                        currentPlayerDict = players_snapshot.get(str(playerId), {})
                        targetPlayerDict = players_snapshot.get(str(targetPlayerId), {})

                        offered = data.get("offered") or {}
                        requested = data.get("requested") or {}

                        offeredCash = int(offered.get("cash", 0))
                        requestedCash = int(requested.get("cash", 0))

                        cur_own = dict(currentPlayerDict.get("propertiesOwnershipShares") or {})
                        cur_vot = dict(currentPlayerDict.get("propertiesVoterShares") or {})
                        tgt_own = dict(targetPlayerDict.get("propertiesOwnershipShares") or {})
                        tgt_vot = dict(targetPlayerDict.get("propertiesVoterShares") or {})

                        properties_snapshot = docProperty.get().to_dict() or {}
                        touched_props: set[str] = set()

                        # Transfer offered properties: playerId -> targetPlayerId
                        apply_property_share_transfer(
                            giver_ownership=cur_own,
                            giver_voter=cur_vot,
                            receiver_ownership=tgt_own,
                            receiver_voter=tgt_vot,
                            transferred_props=offered.get("properties") or {},
                            properties_snapshot=properties_snapshot,
                            touched_props=touched_props,
                            giver_id=str(playerId),
                            receiver_id=str(targetPlayerId),
                        )

                        # Transfer requested properties: targetPlayerId -> playerId
                        apply_property_share_transfer(
                            giver_ownership=tgt_own,
                            giver_voter=tgt_vot,
                            receiver_ownership=cur_own,
                            receiver_voter=cur_vot,
                            transferred_props=requested.get("properties") or {},
                            properties_snapshot=properties_snapshot,
                            touched_props=touched_props,
                            giver_id=str(targetPlayerId),
                            receiver_id=str(playerId),
                        )

                        docPlayer.update(
                            {
                                f"{playerId}.cash": int(currentPlayerDict.get("cash", 0))
                                - offeredCash
                                + requestedCash,
                                f"{targetPlayerId}.cash": int(targetPlayerDict.get("cash", 0))
                                + offeredCash
                                - requestedCash,
                                f"{playerId}.propertiesOwnershipShares": cur_own,
                                f"{playerId}.propertiesVoterShares": cur_vot,
                                f"{targetPlayerId}.propertiesOwnershipShares": tgt_own,
                                f"{targetPlayerId}.propertiesVoterShares": tgt_vot,
                            }
                        )

                        if touched_props:
                            docProperty.update(
                                {
                                    prop_id: properties_snapshot[prop_id]
                                    for prop_id in touched_props
                                    if prop_id in properties_snapshot
                                }
                            )

                        game_details = docGameDetails.get().to_dict() or {}
                        active_trades = list(game_details.get("activeTradesPlayers", []))
                        for pid in (str(targetPlayerId), str(playerId)):
                            if pid in active_trades:
                                active_trades.remove(pid)
                        docGameDetails.update({"activeTradesPlayers": active_trades})

                    confirmation = {"tradeAccepted": tradeAccepted}
                    await manager.send_msg_to_user(confirmation, gameId, targetPlayerId, 208)
                    await manager.send_msg_to_user(confirmation, gameId, str(playerId), 208)

    except WebSocketDisconnect:
        manager.disconnect(gameId, playerId)


def apply_property_share_transfer(
    giver_ownership: dict,
    giver_voter: dict,
    receiver_ownership: dict,
    receiver_voter: dict,
    transferred_props: dict,
    properties_snapshot: dict,
    touched_props: set[str],
    giver_id: str,
    receiver_id: str,
) -> None:
    for prop_id_raw, shares in transferred_props.items():
        prop_id = str(prop_id_raw)
        if not isinstance(shares, dict):
            continue

        own_delta = int(shares.get("ownership", 0))
        vot_delta = int(shares.get("voter", 0))

        if own_delta > 0:
            _transfer_share(giver_ownership, receiver_ownership, prop_id, own_delta)
            if prop_id in properties_snapshot:
                prop_doc = properties_snapshot[prop_id]
                prop_own = dict(prop_doc.get("ownershipShares") or {})
                _transfer_share(prop_own, prop_own, giver_id, own_delta, receiver_key=receiver_id)
                prop_doc["ownershipShares"] = prop_own
                touched_props.add(prop_id)

        if vot_delta > 0:
            _transfer_share(giver_voter, receiver_voter, prop_id, vot_delta)
            if prop_id in properties_snapshot:
                prop_doc = properties_snapshot[prop_id]
                prop_vot = dict(prop_doc.get("voterShares") or {})
                _transfer_share(prop_vot, prop_vot, giver_id, vot_delta, receiver_key=receiver_id)
                prop_doc["voterShares"] = prop_vot
                touched_props.add(prop_id)


def _transfer_share(
    giver_map: dict,
    receiver_map: dict,
    giver_key: str,
    delta: int,
    receiver_key: str | None = None,
) -> None:
    recv_key = receiver_key if receiver_key is not None else giver_key
    new_giver_val = int(giver_map.get(giver_key, 0)) - delta
    if new_giver_val <= 0:
        giver_map.pop(giver_key, None)
    else:
        giver_map[giver_key] = new_giver_val
    receiver_map[recv_key] = int(receiver_map.get(recv_key, 0)) + delta
