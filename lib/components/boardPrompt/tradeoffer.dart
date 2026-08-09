import 'package:flutter/material.dart';
import 'package:monopolyoligarch/services/database/models.dart';
import 'package:monopolyoligarch/services/socket.dart';

class OfferTrade extends StatefulWidget {
  final Player targetplayer;
  final Player currentplayer;
  final VoidCallback onClose;
  final GameClient socketClient;
  const OfferTrade({
    super.key,
    required this.targetplayer,
    required this.currentplayer,
    required this.onClose,
    required this.socketClient,
  });

  @override
  State<OfferTrade> createState() => _OfferTradeState();
}

class _OfferTradeState extends State<OfferTrade> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          "Player ${widget.targetplayer.name} has offered you a trade!",
          style: theme.textTheme.bodyLarge,
        ),
        Text(
          "Do you want to accept the trade?",
          style: theme.textTheme.bodyLarge,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
                  if (states.contains(WidgetState.pressed)) {
                    return theme.colorScheme.inversePrimary;
                  }
                  return theme.colorScheme.tertiary;
                }),
              ),
              onPressed: () {
                widget.socketClient.sendMessagetoServer({"currentPlayer": widget.currentplayer.id, "targetPlayer": widget.targetplayer.id}, "tradeAccepted");
                widget.onClose();
              },
              child: const Text("Accept Trade"),
            ),
            ElevatedButton(
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
                  if (states.contains(WidgetState.pressed)) {
                    return theme.colorScheme.inversePrimary;
                  }
                  return theme.colorScheme.error;
                }),
              ),
              onPressed: () {
                widget.socketClient.sendMessagetoServer({"currentPlayer": widget.currentplayer.id, "targetPlayer": widget.targetplayer.id}, "tradeDeclined");
                widget.onClose();
              },
              child: const Text("Decline Trade"),
            ),
          ],
        ),
      ],
    );
  }
}
