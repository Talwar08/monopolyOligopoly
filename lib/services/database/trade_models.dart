class ShareOffer {
  final int ownership;
  final int voter;

  const ShareOffer({required this.ownership, required this.voter});

  ShareOffer copyWith({int? ownership, int? voter}) {
    return ShareOffer(
      ownership: ownership ?? this.ownership,
      voter: voter ?? this.voter,
    );
  }

  Map<String, int> toJson() => {'ownership': ownership, 'voter': voter};

  factory ShareOffer.fromJson(Map<String, dynamic> json) {
    return ShareOffer(
      ownership: _parseInt(json['ownership']),
      voter: _parseInt(json['voter']),
    );
  }

  @override
  String toString() => 'ShareOffer(ownership: $ownership, voter: $voter)';
}

class TradeSide {
  final int cash;
  final Map<int, ShareOffer> properties;

  const TradeSide({this.cash = 0, this.properties = const {}});

  Map<String, dynamic> toJson() => {
    'cash': cash,
    'properties': properties.map(
      (id, shares) => MapEntry(id.toString(), shares.toJson()),
    ),
  };

  factory TradeSide.fromJson(Map<String, dynamic> json) {
    final rawProps = json['properties'];
    final Map<int, ShareOffer> parsedProperties = {};
    if (rawProps is Map) {
      rawProps.forEach((key, value) {
        final propId = int.tryParse(key.toString());
        if (propId != null && value is Map) {
          parsedProperties[propId] = ShareOffer.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }
    return TradeSide(
      cash: _parseInt(json['cash']),
      properties: parsedProperties,
    );
  }

  @override
  String toString() => 'TradeSide(cash: $cash, properties: $properties)';
}

class TradeSessionState {
  final TradeSide partnerOffer;
  final TradeSide? proposedMyOffer;
  final bool isProposalPending;
  final bool awaitingMyDecision;
  final bool? finalResult;

  const TradeSessionState({
    this.partnerOffer = const TradeSide(),
    this.proposedMyOffer,
    this.isProposalPending = false,
    this.awaitingMyDecision = false,
    this.finalResult,
  });

  TradeSessionState withPartnerOffer(TradeSide newPartnerOffer) {
    return TradeSessionState(
      partnerOffer: newPartnerOffer,
      proposedMyOffer: proposedMyOffer,
      isProposalPending: isProposalPending,
      awaitingMyDecision: awaitingMyDecision,
      finalResult: finalResult,
    );
  }

  TradeSessionState asSentProposal({
    required TradeSide myOffer,
    required TradeSide partnerOffer,
  }) {
    return TradeSessionState(
      partnerOffer: partnerOffer,
      proposedMyOffer: myOffer,
      isProposalPending: true,
      awaitingMyDecision: false,
    );
  }

  TradeSessionState asReceivedProposal({
    required TradeSide myOffer,
    required TradeSide partnerOffer,
  }) {
    return TradeSessionState(
      partnerOffer: partnerOffer,
      proposedMyOffer: myOffer,
      isProposalPending: true,
      awaitingMyDecision: true,
    );
  }

  TradeSessionState withFinalResult(bool accepted) {
    return TradeSessionState(
      partnerOffer: partnerOffer,
      proposedMyOffer: accepted ? proposedMyOffer : null,
      isProposalPending: accepted,
      awaitingMyDecision: false,
      finalResult: accepted,
    );
  }

  TradeSessionState clearFinalResult() {
    return TradeSessionState(
      partnerOffer: partnerOffer,
      proposedMyOffer: proposedMyOffer,
      isProposalPending: isProposalPending,
      awaitingMyDecision: awaitingMyDecision,
    );
  }
}

int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
