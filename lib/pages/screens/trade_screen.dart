import 'package:material_ui/material_ui.dart';
import 'package:monopolyoligarch/components/addcash.dart';
import 'package:monopolyoligarch/components/addproperties.dart';
import 'package:monopolyoligarch/components/circularshareholderpercentage.dart';
import 'package:monopolyoligarch/components/deleteButton.dart';
import 'package:monopolyoligarch/constants/monoployboard.dart';
import 'package:monopolyoligarch/services/database/models.dart';
import 'package:monopolyoligarch/services/database/trade_models.dart';
import 'package:monopolyoligarch/services/snackbar.dart';
import 'package:monopolyoligarch/services/socket.dart';

class TradeLedgerScreen extends StatefulWidget {
  final Player currentPlayer;
  final Player targetPlayer;
  final double width;
  final GameClient socketClient;
  final ValueNotifier<TradeSessionState> requestedTradeItemsNotifier;

  const TradeLedgerScreen({
    super.key,
    required this.currentPlayer,
    required this.targetPlayer,
    required this.width,
    required this.socketClient,
    required this.requestedTradeItemsNotifier,
  });

  @override
  State<TradeLedgerScreen> createState() => _TradeLedgerScreenState();
}

class _TradeLedgerScreenState extends State<TradeLedgerScreen> {
  // Local Trade Ledger Offer Data
  int offerCash = 0;
  final Map<int, ShareOffer> offerProperties = {};

  final Set<int> _propertyIdsShowingDelete = {};

  @override
  void initState() {
    super.initState();
    widget.requestedTradeItemsNotifier.addListener(_onTradeStateChanged);
  }

  @override
  void dispose() {
    widget.requestedTradeItemsNotifier.removeListener(_onTradeStateChanged);
    super.dispose();
  }

  void _onTradeStateChanged() {
    if (!mounted) return;
    final state = widget.requestedTradeItemsNotifier.value;
    if (state.finalResult != null) {
      final accepted = state.finalResult!;
      widget.requestedTradeItemsNotifier.value = state.clearFinalResult();
      if (accepted) {
        showSnackbar(context, "Trade accepted!", false);
        Navigator.of(context).pop();
      } else {
        showSnackbar(
          context,
          "Trade proposal rejected. You can continue negotiating.",
          true,
        );
      }
    }
  }

  void _sendTradeUpdate() {
    widget.socketClient.sendMsgToUser(
      targetPlayerId: widget.targetPlayer.id,
      statusCode: 206,
      msg: TradeSide(cash: offerCash, properties: offerProperties).toJson(),
    );
  }

  Map<int, ShareOffer> _buildCurrentPlayerPropertiesMap() {
    final Set<int> propertyIds = {
      ...widget.currentPlayer.propertiesOwnershipShares.keys,
      ...widget.currentPlayer.propertiesVoterShares.keys,
    };
    return {
      for (final id in propertyIds)
        id: ShareOffer(
          ownership: widget.currentPlayer.propertiesOwnershipShares[id] ?? 0,
          voter: widget.currentPlayer.propertiesVoterShares[id] ?? 0,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          "Trade Ledger",
          style: theme.textTheme.bodyLarge!.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.hintColor),
      ),
      body: ValueListenableBuilder<TradeSessionState>(
        valueListenable: widget.requestedTradeItemsNotifier,
        builder: (context, tradeState, _) {
          final TradeSide myDisplayedSide =
              tradeState.isProposalPending && tradeState.proposedMyOffer != null
                  ? tradeState.proposedMyOffer!
                  : TradeSide(cash: offerCash, properties: offerProperties);
          final TradeSide partnerDisplayedSide = tradeState.partnerOffer;
          final bool canEditOffer = !tradeState.isProposalPending;

          return Column(
            children: [
              // --- TOP SECTION: THE SPLIT LEDGER ---
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.primaryColor, width: 2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildLedgerColumn(
                            title: "YOU GIVE",
                            playerName: widget.currentPlayer.name,
                            cash: myDisplayedSide.cash,
                            propertiesMap: myDisplayedSide.properties,
                            isOffer: true,
                            canDelete: canEditOffer,
                            theme: theme,
                          ),
                        ),
                        const VerticalDivider(
                          color: Colors.black87,
                          thickness: 2,
                          width: 2,
                        ),
                        Expanded(
                          child: _buildLedgerColumn(
                            title: "YOU GET",
                            playerName: widget.targetPlayer.name,
                            cash: partnerDisplayedSide.cash,
                            propertiesMap: partnerDisplayedSide.properties,
                            isOffer: false,
                            canDelete: false,
                            theme: theme,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- BOTTOM SECTION: THE CONTROLS ---
              Container(
                padding: const EdgeInsets.all(24.0),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: SafeArea(
                  child: _buildBottomControls(
                    theme: theme,
                    tradeState: tradeState,
                    myDisplayedSide: myDisplayedSide,
                    partnerDisplayedSide: partnerDisplayedSide,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBottomControls({
    required ThemeData theme,
    required TradeSessionState tradeState,
    required TradeSide myDisplayedSide,
    required TradeSide partnerDisplayedSide,
  }) {
    if (!tradeState.isProposalPending) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.all(theme.primaryColor),
                ),
                onPressed: () {
                  debugPrint("Add Cash");
                  showDialog<int>(
                    context: context,
                    builder: (context) =>
                        AddCash(maxCash: widget.currentPlayer.cash),
                  ).then((addedCash) {
                    if (addedCash != null && mounted) {
                      setState(() {
                        offerCash = addedCash;
                      });
                      debugPrint("added cash $addedCash");
                      _sendTradeUpdate();
                    }
                  });
                },
                icon: Icon(
                  Icons.add_circle_outline,
                  color: theme.hintColor,
                  weight: 50,
                ),
                label: Text(
                  "Add Cash",
                  style: theme.textTheme.titleLarge!.copyWith(
                    color: theme.hintColor,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ElevatedButton.icon(
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.all(theme.primaryColor),
                ),
                onPressed: () {
                  debugPrint("Add Properties");
                  final currentPlayerProperties =
                      _buildCurrentPlayerPropertiesMap();
                  showDialog<Map<int, ShareOffer>>(
                    context: context,
                    builder: (context) =>
                        AddProperties(propertiesData: currentPlayerProperties),
                  ).then((addedProperties) {
                    if (addedProperties != null && mounted) {
                      setState(() {
                        offerProperties.addAll(addedProperties);
                      });
                      _sendTradeUpdate();
                    }
                  });
                },
                icon: Icon(
                  Icons.add_circle_outline,
                  color: theme.hintColor,
                  weight: 50,
                ),
                label: Text(
                  "Add Property",
                  style: theme.textTheme.titleLarge!.copyWith(
                    color: theme.hintColor,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.tertiary,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () {
                final myOffer = TradeSide(
                  cash: offerCash,
                  properties: Map<int, ShareOffer>.from(offerProperties),
                );
                final partnerOffer = tradeState.partnerOffer;
                widget.requestedTradeItemsNotifier.value = tradeState
                    .asSentProposal(
                      myOffer: myOffer,
                      partnerOffer: partnerOffer,
                    );
                widget.socketClient.sendMsgToUser(
                  targetPlayerId: widget.targetPlayer.id,
                  statusCode: 207,
                  msg: {
                    "offered": myOffer.toJson(),
                    "requested": partnerOffer.toJson(),
                  },
                );
              },
              child: const Text(
                "PROPOSE TRADE",
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (!tradeState.awaitingMyDecision) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            Text(
              "Waiting for ${widget.targetPlayer.name} to confirm...",
              style: theme.textTheme.bodyLarge!.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.tertiary,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: () {
              widget.socketClient.sendMessagetoServer({
                "tradeAccepted": true,
                "targetPlayerId": widget.targetPlayer.id,
                "offered": myDisplayedSide.toJson(),
                "requested": partnerDisplayedSide.toJson(),
              }, "finaliseTrade");
            },
            child: const Text(
              "ACCEPT TRADE",
              style: TextStyle(
                fontSize: 16,
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Expanded(
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: () {
              widget.socketClient.sendMessagetoServer({
                "tradeAccepted": false,
                "targetPlayerId": widget.targetPlayer.id,
              }, "finaliseTrade");
            },
            child: const Text(
              "REJECT TRADE",
              style: TextStyle(
                fontSize: 16,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLedgerColumn({
    required String title,
    required String playerName,
    required int cash,
    required Map<int, ShareOffer> propertiesMap,
    required bool isOffer,
    required bool canDelete,
    required ThemeData theme,
  }) {
    final ledgerStyle = TextStyle(
      fontFamily: 'serif',
      color: theme.hintColor,
      fontSize: 16,
    );

    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                title,
                style: theme.textTheme.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            Center(
              child: Text("($playerName)", style: theme.textTheme.bodyMedium),
            ),
            Divider(color: theme.primaryColor),
            const SizedBox(height: 8),
            Text(
              "CASH:",
              style: ledgerStyle.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              cash > 0 ? "\$$cash" : "\$0",
              style: ledgerStyle.copyWith(
                color: isOffer
                    ? theme.colorScheme.error
                    : theme.colorScheme.tertiary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "PROPERTIES:",
              style: ledgerStyle.copyWith(fontWeight: FontWeight.bold),
            ),
            if (propertiesMap.isEmpty)
              Text(
                "- None -",
                style: ledgerStyle.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.primary,
                ),
              ),
            Column(
              spacing: 10,
              children: [
                ...propertiesMap.entries.map(
                  (entry) =>
                      buildPropertyRow(entry.key, entry.value, theme, canDelete),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget buildPropertyRow(
    int propertyId,
    ShareOffer shares,
    ThemeData theme,
    bool canDelete,
  ) {
    final Property property = properties[propertyId] as Property;
    final bool showDeleteButton =
        canDelete && _propertyIdsShowingDelete.contains(propertyId);

    void toggleDeleteButton() {
      if (!canDelete) return;
      setState(() {
        if (showDeleteButton) {
          _propertyIdsShowingDelete.remove(propertyId);
        } else {
          _propertyIdsShowingDelete.add(propertyId);
        }
      });
    }

    return GestureDetector(
      key: ValueKey(propertyId),
      onTap: toggleDeleteButton,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            width: widget.width * 0.2,
            child: Text(
              overflow: TextOverflow.ellipsis,
              property.name,
              style: theme.textTheme.bodyMedium!.copyWith(color: Colors.white),
            ),
          ),
          showDeleteButton
              ? DeleteButton(
                  size: 30,
                  color: theme.colorScheme.error,
                  onPressed: () {
                    setState(() {
                      _propertyIdsShowingDelete.remove(propertyId);
                      offerProperties.remove(propertyId);
                    });
                    _sendTradeUpdate();
                  },
                )
              : Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularSharePercentage(
                      progress: shares.ownership / 100,
                      height: 50,
                      thickness: 6,
                      backgroundColor: Colors.grey.shade300,
                      progressColor: theme.colorScheme.inversePrimary,
                    ),
                    CircularSharePercentage(
                      progress: shares.voter / 100,
                      height: 40,
                      thickness: 6,
                      backgroundColor: Colors.grey.shade300,
                      progressColor: theme.focusColor,
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "${shares.ownership}%",
                          style: theme.textTheme.bodySmall!.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.inversePrimary,
                          ),
                        ),
                        Text(
                          "${shares.voter}%",
                          style: theme.textTheme.bodySmall!.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.focusColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ],
      ),
    );
  }
}
