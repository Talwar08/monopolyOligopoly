import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monopolyoligarch/components/boardPrompt/viewsquarecard.dart';
import 'package:monopolyoligarch/components/board_action_prompt.dart';
import 'package:monopolyoligarch/constants/monoployboard.dart';
import 'package:monopolyoligarch/pages/screens/accountActions.dart';
import 'package:monopolyoligarch/pages/screens/dashboard.dart';
import 'package:monopolyoligarch/pages/screens/portfolio.dart';
import 'package:monopolyoligarch/pages/screens/trade_screen.dart';
import 'package:monopolyoligarch/services/database/database_service.dart';
import 'package:monopolyoligarch/services/database/models.dart';
import 'package:monopolyoligarch/services/database/trade_models.dart';
import 'package:monopolyoligarch/services/snackbar.dart';
import 'package:monopolyoligarch/services/socket.dart';

class HomePage extends StatefulWidget {
  final double height;
  final double width;
  final Player currentPlayer;
  final FirebaseFirestore firestoreInstance;
  final DatabaseService database;
  final int gameId;
  const HomePage({
    super.key,
    required this.width,
    required this.height,
    required this.currentPlayer,
    required this.firestoreInstance,
    required this.database,
    required this.gameId,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedScreenIndex = 1;
  GameClient socketClient = locator<GameClient>();

  Map<String, dynamic> gameDetails = {
    "playerOrder": [],
    "turn": 0,
    "cashPool": 0,
  };

  bool isScreenIgnored = true;
  bool showPrompt = false;
  dynamic promptInputData = 0;
  Color? promptColor;
  PromptType promptType = PromptType.turnDisplay;

  late Player currentPlayer;
  final Map<int, int> _propertyValuations = {};
  StreamSubscription<DocumentSnapshot>? _playerStreamSub;
  StreamSubscription<DocumentSnapshot>? _propertyStreamSub;

  final requestedTradeItemsNotifier = ValueNotifier<TradeSessionState>(
    const TradeSessionState(),
  );

  List<Widget> get pages => [
    const Portfolio(),
    Dashboard(
      height: widget.height,
      width: widget.width,
      currentPlayer: currentPlayer,
      database: widget.database,
      socketClient: socketClient,
    ),
    const AccountActions(),
  ];

  int computeNetWorth(Player player) {
    double netWorth = player.cash.toDouble();
    final Set<int> ownedPropertyIds = {
      ...player.propertiesOwnershipShares.keys,
      ...player.propertiesVoterShares.keys,
    };

    for (final propId in ownedPropertyIds) {
      final int valuation =
          _propertyValuations[propId] ??
          (properties[propId] is Property
              ? (properties[propId] as Property).valuation
              : 0);
      final int ownership = player.propertiesOwnershipShares[propId] ?? 0;
      final int voter = player.propertiesVoterShares[propId] ?? 0;

      netWorth +=
          valuation * (ownership / 100.0) * 0.75 +
          valuation * (voter / 100.0) * 0.25;
    }

    return netWorth.round();
  }

  void onScreenSelected(int index) {
    setState(() {
      selectedScreenIndex = index;
    });
  }

  void listentoPlayerStream(int gameId) {
    debugPrint("Listening to Player Stream");
    listentoPropertyStream(gameId);

    _playerStreamSub?.cancel();
    _playerStreamSub = widget.firestoreInstance
        .collection(gameId.toString())
        .doc("players")
        .snapshots()
        .listen((DocumentSnapshot snapshot) {
          if (!snapshot.exists || snapshot.data() == null) return;

          final rawPlayersSnapshot = Map<String, dynamic>.from(
            snapshot.data() as Map,
          );

          Player? updatedCurrentPlayer;
          for (final entry in rawPlayersSnapshot.entries) {
            final int playerId = int.parse(entry.key);
            final Map<String, dynamic> rawPlayerData =
                Map<String, dynamic>.from(entry.value as Map);

            rawPlayerData["id"] = playerId;
            rawPlayerData["isCurrentPlayer"] = playerId == currentPlayer.id;

            final Player player = Player.fromMap(rawPlayerData);
            player.netWorth = computeNetWorth(player);
            widget.database.insertPlayer(player);

            if (playerId == currentPlayer.id) {
              updatedCurrentPlayer = player;
            }
          }

          if (updatedCurrentPlayer != null && mounted) {
            setState(() {
              currentPlayer = updatedCurrentPlayer!;
            });
          }
          debugPrint("Processed Player Stream snapshot");
        });
  }

  void listentoPropertyStream(int gameId) {
    debugPrint("Listening to Property Stream");

    _propertyStreamSub?.cancel();
    _propertyStreamSub = widget.firestoreInstance
        .collection(gameId.toString())
        .doc("properties")
        .snapshots()
        .listen((DocumentSnapshot snapshot) {
          if (!snapshot.exists || snapshot.data() == null) return;

          final rawPropertiesSnapshot = Map<String, dynamic>.from(
            snapshot.data() as Map,
          );

          for (final entry in rawPropertiesSnapshot.entries) {
            final int propId = int.parse(entry.key);
            final Map<String, dynamic> rawPropertyData =
                Map<String, dynamic>.from(entry.value as Map);
            rawPropertyData["id"] = propId;

            final Property property = Property.fromMap(rawPropertyData);
            _propertyValuations[propId] = property.valuation;
            widget.database.insertProperty(property);
          }

          if (mounted) {
            setState(() {
              currentPlayer.netWorth = computeNetWorth(currentPlayer);
            });
          }
          debugPrint("Processed Property Stream snapshot");
        });
  }

  void onSocketDataReceived() {
    debugPrint("Socket Data Trigger ${socketClient.userData.value.toString()}");

    if (socketClient.userData.value == null) return;

    final int statusCode = socketClient.userData.value[0];
    final dynamic userData = socketClient.userData.value[1];

    debugPrint("page: $statusCode");

    switch (statusCode) {
      case 201:
        setState(() {
          gameDetails["playerOrder"] = userData
              .map<int>((item) => int.parse(item))
              .toList();

          for (var entry
              in (gameDetails["playerOrder"] as List).asMap().entries) {
            int index = entry.key;
            int item = entry.value;

            if (currentPlayer.id == item) {
              currentPlayer.playerTurn = index + 1;
            }
          }

          promptInputData = currentPlayer.playerTurn;
          promptColor = null;
          promptType = PromptType.turnDisplay;
        });
        debugPrint("1: $showPrompt, $promptInputData, $promptColor");
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            setState(() {
              showPrompt = true;
              isScreenIgnored = false;
            });
          }
        });
        socketClient.userData.value = null;
        break;

      case 202:
        if (int.parse(userData[0]) != currentPlayer.id) {
          widget.database
              .getParamofPlayer(int.parse(userData[0]), "username")
              .then((username) {
                if (!mounted) return;
                setState(() {
                  promptInputData = [username, userData[1], userData[2]];
                  promptColor = null;
                  promptType = PromptType.playerMovement;
                });
                Future.delayed(const Duration(milliseconds: 100), () {
                  if (mounted) {
                    setState(() {
                      showPrompt = true;
                      isScreenIgnored = false;
                    });
                  }
                });
              });
        }
        socketClient.userData.value = null;
        break;

      case 203:
        if (userData[0] != currentPlayer.id) {
          widget.database.getParamofPlayer(userData[0], "username").then((
            username,
          ) {
            if (!mounted) return;
            setState(() {
              promptInputData = [username, userData[1]];
              promptColor = null;
              promptType = PromptType.playerBoughtProperty;
            });
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted) {
                setState(() {
                  showPrompt = true;
                  isScreenIgnored = false;
                });
              }
            });
          });
        } else {
          showSnackbar(
            context,
            "Successfully bought ${properties[userData[1]].name}",
            false,
          );
        }
        socketClient.userData.value = null;
        break;

      case 204:
        widget.database.getPlayer(userData).then((player) {
          if (!mounted) return;
          setState(() {
            promptInputData = [player, currentPlayer];
            promptColor = null;
            promptType = PromptType.tradeOffer;
          });
          Future.delayed(const Duration(milliseconds: 100), () {
            if (mounted) {
              setState(() {
                showPrompt = true;
                isScreenIgnored = false;
              });
            }
          });
        });
        socketClient.userData.value = null;
        break;

      case 205:
        if (userData[1]) {
          requestedTradeItemsNotifier.value = const TradeSessionState();
          widget.database.getPlayer(userData[0]).then((targetPlayer) {
            if (!mounted) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => TradeLedgerScreen(
                  currentPlayer: currentPlayer,
                  targetPlayer: targetPlayer!,
                  width: widget.width,
                  socketClient: socketClient,
                  requestedTradeItemsNotifier: requestedTradeItemsNotifier,
                ),
              ),
            );
          });
        } else {
          debugPrint("Trade Rejects screen");
        }
        socketClient.userData.value = null;
        break;

      case 206:
        if (!requestedTradeItemsNotifier.value.isProposalPending) {
          requestedTradeItemsNotifier.value = requestedTradeItemsNotifier.value
              .withPartnerOffer(userData as TradeSide);
        }
        socketClient.userData.value = null;
        break;

      case 207:
        final (partnerOffer, myOffer) = userData as (TradeSide, TradeSide);
        requestedTradeItemsNotifier.value = requestedTradeItemsNotifier.value
            .asReceivedProposal(myOffer: myOffer, partnerOffer: partnerOffer);
        socketClient.userData.value = null;
        break;

      case 208:
        final accepted = userData as bool;
        requestedTradeItemsNotifier.value = requestedTradeItemsNotifier.value
            .withFinalResult(accepted);
        socketClient.userData.value = null;
        break;
    }

    debugPrint("success");
  }

  @override
  void initState() {
    super.initState();
    currentPlayer = widget.currentPlayer;
    currentPlayer.netWorth = computeNetWorth(currentPlayer);

    socketClient.userData.addListener(onSocketDataReceived);

    if (socketClient.userData.value != null) {
      onSocketDataReceived();
    }

    listentoPlayerStream(widget.gameId);
  }

  @override
  void dispose() {
    _playerStreamSub?.cancel();
    _propertyStreamSub?.cancel();
    socketClient.userData.removeListener(onSocketDataReceived);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void promptFunction() {
      debugPrint(
        "Prompt function: $promptType, ${gameDetails["playerOrder"][gameDetails["turn"]]} == ${currentPlayer.id}",
      );
      if (gameDetails["playerOrder"][0] == currentPlayer.id &&
          promptType == PromptType.turnDisplay) {
        setState(() {
          showPrompt = true;
          isScreenIgnored = false;
          promptType = PromptType.rollDice;
          promptInputData = currentPlayer;
        });
      } else if (promptType == PromptType.rollDice &&
          gameDetails["playerOrder"][gameDetails["turn"]] ==
              currentPlayer.id) {
        setState(() {
          promptType = PromptType.buyProperty;
          showPrompt = false;
          isScreenIgnored = false;
        });
      } else {
        setState(() {
          showPrompt = false;
          isScreenIgnored = true;
          promptType = PromptType.none;
        });
      }
    }

    final theme = Theme.of(context);
    debugPrint(
      "2: $showPrompt, $promptInputData, $promptColor, ${promptType == PromptType.buyProperty}, $isScreenIgnored",
    );
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          pages[selectedScreenIndex],
          IgnorePointer(
            ignoring: isScreenIgnored,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 400),
              opacity: showPrompt || promptType == PromptType.buyProperty
                  ? 1.0
                  : 0.0,
              child: GestureDetector(
                onTap: () {
                  debugPrint("clicked");
                  if (promptType == PromptType.playerMovement ||
                      promptType == PromptType.playerBoughtProperty) {
                    setState(() {
                      showPrompt = false;
                      isScreenIgnored = true;
                    });
                  }
                },
                child: Container(
                  width: double.infinity,
                  height: double.infinity,
                  color: Colors.black.withValues(alpha: 0.7),
                  child: promptType == PromptType.buyProperty
                      ? ViewSquareCard(
                          height: widget.height,
                          width: widget.width,
                          square: properties[currentPlayer.position],
                          socketClient: socketClient,
                          database: widget.database,
                          currentPlayer: currentPlayer,
                          onFinish: promptFunction,
                          gameDetails: gameDetails,
                        )
                      : const SizedBox(),
                ),
              ),
            ),
          ),
          showPrompt
              ? BoardActionPrompt(
                  isVisible: showPrompt,
                  width: widget.width,
                  color: null,
                  onButtonPress: promptFunction,
                  inputData: promptInputData,
                  promptType: promptType,
                  height: widget.height,
                  socketClient: socketClient,
                  requestedTradeItemsNotifier: requestedTradeItemsNotifier,
                )
              : SizedBox(),
        ],
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedScreenIndex,
        onTap: onScreenSelected,

        type: BottomNavigationBarType.fixed,
        selectedItemColor: theme.colorScheme.tertiary,
        unselectedItemColor: theme.colorScheme.onPrimary,
        backgroundColor: theme.cardColor,

        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.location_city_rounded),
            label: "Porfolio",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.wallet), label: "Dashboard"),
          BottomNavigationBarItem(
            icon: Icon(Icons.feed_sharp),
            label: "Hot Feed",
          ),
        ],
      ),
    );
  }
}
