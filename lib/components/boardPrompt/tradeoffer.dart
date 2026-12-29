import 'package:material_ui/material_ui.dart';
import 'package:monopolyoligarch/constants/typedefs.dart';
import 'package:monopolyoligarch/pages/screens/trade_screen.dart';
import 'package:monopolyoligarch/services/database/models.dart';
import 'package:monopolyoligarch/services/socket.dart';

class OfferTrade extends StatefulWidget {
  final Player targetplayer;
  final Player currentplayer;
  final VoidCallback onClose;
  final GameClient socketClient;
  final double width;
  final ValueNotifier<TypePair<int, List<MapEntry<Property, List<int>>>>>
  requestedTradeItemsNotifier;
  const OfferTrade({
    super.key,
    required this.targetplayer,
    required this.currentplayer,
    required this.onClose,
    required this.socketClient,
    required this.width,
    required this.requestedTradeItemsNotifier,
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
      spacing: 20,
      children: [
        Text.rich(
          TextSpan(
            style: theme.textTheme.bodyLarge,
            children: <TextSpan>[
              const TextSpan(text: 'Player '),
              TextSpan(
                text: widget.targetplayer.name,
                style: const TextStyle(
                  color: Colors.amber, // Highlight color
                  fontWeight: FontWeight.bold,
                ),
              ),

              const TextSpan(
                text:
                    ' has offered you a trade!\nDo you want to accept the trade?',
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            ElevatedButton(
              style: ButtonStyle(
                padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
                  EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                ),
                backgroundColor: WidgetStateProperty.resolveWith<Color>((
                  states,
                ) {
                  if (states.contains(WidgetState.pressed)) {
                    return theme.colorScheme.inversePrimary;
                  }
                  return theme.colorScheme.tertiary;
                }),
              ),
              onPressed: () {
                widget.socketClient.sendMessagetoServer({
                  "targetPlayer": widget.targetplayer.id,
                }, "tradeAccepted");
                widget.onClose();
                widget.requestedTradeItemsNotifier.value = (
                  0,
                  <MapEntry<Property, List<int>>>[],
                );
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => TradeLedgerScreen(
                      currentPlayer: widget.currentplayer,
                      targetPlayer: widget.targetplayer,
                      width: widget.width,
                      socketClient: widget.socketClient,
                      requestedTradeItemsNotifier:
                          widget.requestedTradeItemsNotifier,
                    ),
                  ),
                );
              },
              child: Text(
                "Accept Trade",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            ElevatedButton(
              style: ButtonStyle(
                padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
                  EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                ),
                backgroundColor: WidgetStateProperty.resolveWith<Color>((
                  states,
                ) {
                  if (states.contains(WidgetState.pressed)) {
                    return theme.colorScheme.inversePrimary;
                  }
                  return theme.colorScheme.error;
                }),
              ),
              onPressed: () {
                widget.socketClient.sendMessagetoServer({
                  "targetPlayer": widget.targetplayer.id,
                }, "tradeDeclined");
                widget.onClose();
              },
              child: Text(
                "Decline Trade",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
