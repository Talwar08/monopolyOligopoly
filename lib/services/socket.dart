import 'package:monopolyoligarch/constants/monoployboard.dart';
import 'package:monopolyoligarch/constants/typedefs.dart';
import 'package:monopolyoligarch/services/database/database_service.dart';
import 'package:monopolyoligarch/services/database/models.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:get_it/get_it.dart';

// Create the global locator
final GetIt locator = GetIt.instance;

class GameClient {
  late WebSocketChannel _channel;
  final String gameId;
  final int currentPlayerId;
  final VoidCallback onGameStarted;
  final DatabaseService database;
  final ValueNotifier<dynamic> userData = ValueNotifier(null);
  GameClient({
    required this.gameId,
    required this.currentPlayerId,
    required this.onGameStarted,
    required this.database,
  }) {
    final url =
        'wss://oligarch-websocket-server-v7xkx4cedq-ez.a.run.app/ws/$gameId/$currentPlayerId';
    _channel = WebSocketChannel.connect(Uri.parse(url));
    debugPrint("Socket Connected");

    _channel.stream.listen(
      (message) {
        final Map<String, dynamic> data = jsonDecode(message);
        _handleServerEvent(data);
      },
      onError: (error) => debugPrint('Socket Error: $error'),
      onDone: () => debugPrint('Socket Disconnected'),
    );
  }

  void _handleServerEvent(Map<String, dynamic> data) {
    final int statusCode = data['statusCode'];
    debugPrint("Socket: $statusCode");
    switch (statusCode) {
      case 201:
        debugPrint("Game Stared: $data");
        userData.value = [statusCode, data["data"].toList()];
        onGameStarted();
        break;

      case 202:
        debugPrint("Player moved: $data");
        userData.value = [statusCode, data["data"].toList()];
        break;

      case 203:
        debugPrint("Property Bought: $data");

        int playerId = int.parse(data["data"].toList()[0]);
        int propertyId = int.parse(data["data"].toList()[1]);
        userData.value = [statusCode, [playerId, propertyId]];
        break;
        
      case 204:
        debugPrint("Trade Offered: $data");
        userData.value = [statusCode, int.parse(data["playerId"])];
        break;
      
      case 205:
        debugPrint("Trade Accepted: $data");
        userData.value = [statusCode, [int.parse(data["playerId"]), data["TradeAccepted"]]];
        break;
    
      case 206:
        debugPrint("Updated Trade Offer: $data");

        final int offeredCash = data["offeredCash"] is int
            ? data["offeredCash"] as int
            : int.tryParse(data["offeredCash"]?.toString() ?? '') ?? 0;

        final List<dynamic> rawProperties =
            (data["offerProperties"] as List<dynamic>?) ?? [];
        final List<MapEntry<Property, List<int>>> offeredProperties =
            rawProperties.map<MapEntry<Property, List<int>>>((item) {
              final map = Map<String, dynamic>.from(item as Map);
              final property = properties[map["propertyId"] as int] as Property;
              final shares = List<int>.from(map["shares"] as List);
              return MapEntry(property, shares);
            }).toList();

        debugPrint(
          "Parsed Trade Offer: cash=$offeredCash, properties=$offeredProperties",
        );
        final TypePair<int, List<MapEntry<Property, List<int>>>> tradeOffer = (
          offeredCash,
          offeredProperties,
        );
        userData.value = [statusCode, tradeOffer];
        break;
    }
  }

  void startGame() {
    _channel.sink.add(jsonEncode({"action": "startGame"}));
  }

  void sendMessagetoServer(Map<String, dynamic> msg, String action) {
    msg["action"] = action;
    _channel.sink.add(jsonEncode(msg));
  }

  void leaveGame() {
    _channel.sink.close();
  }
}
