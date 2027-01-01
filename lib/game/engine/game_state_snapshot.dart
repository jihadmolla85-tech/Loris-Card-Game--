
import '../models/loris_card.dart';

/// Serializable state required to save and resume a LORIS match.
class GameStateSnapshot {
  const GameStateSnapshot({
    this.version = 1,
    required this.dealerIndex,
    required this.dealerAdvanced,
    required this.teamAScore,
    required this.teamBScore,
    this.playerCount,
    this.originalDeck = const [],
    this.hands = const [],
    this.trumpSuit,
    this.lorisTrump = false,
    this.biddingTeam,
    this.bidAmount,
    this.trickPlays = const [],
    this.firstPlayerIndex,
    this.completedTricks = 0,
    this.biddingTeamTricks = 0,
    this.isRoundScored = false,
    this.sixteenCallStatus = 'notCalled',
    this.sixteenCompletedTricks = 0,
    this.sixteenBiddingTeamTricks = 0,
    this.sixteenLastTrickWinnerIndex,
    this.sixteenCallerIndex,
    this.sixteenBiddingTeamPoints = 0,
    this.sixteenOpposingTeamPoints = 0,
    this.hasSixteenCallState = true,
    this.redealShouldRedeal = false,
    this.redealReasons = const [],
    this.redealDealerIndex,
  });

  final int version;
  final int dealerIndex;
  final bool dealerAdvanced;
  final int teamAScore;
  final int teamBScore;

  final int? playerCount;
  final List<Card> originalDeck;
  final List<List<Card>> hands;

  final Suit? trumpSuit;
  final bool lorisTrump;
  final int? biddingTeam;
  final int? bidAmount;
  final List<SnapshotTrickPlay> trickPlays;

  final int? firstPlayerIndex;
  final int completedTricks;
  final int biddingTeamTricks;
  final bool isRoundScored;

  final String sixteenCallStatus;
  final int sixteenCompletedTricks;
  final int sixteenBiddingTeamTricks;
  final int? sixteenLastTrickWinnerIndex;
  final int? sixteenCallerIndex;
  final int sixteenBiddingTeamPoints;
  final int sixteenOpposingTeamPoints;
  /// False when loading a pre-16-call save that omitted the rule-state fields.
  final bool hasSixteenCallState;

  final bool redealShouldRedeal;
  final List<String> redealReasons;
  final int? redealDealerIndex;

  Map<String, dynamic> toJson() => {
        'version': version,
        'dealerIndex': dealerIndex,
        'dealerAdvanced': dealerAdvanced,
        'teamAScore': teamAScore,
        'teamBScore': teamBScore,
        'playerCount': playerCount,
        'originalDeck': originalDeck.map(_cardToJson).toList(),
        'hands': hands
            .map((hand) => hand.map(_cardToJson).toList())
            .toList(),
        'trumpSuit': trumpSuit?.name,
        'lorisTrump': lorisTrump,
        'biddingTeam': biddingTeam,
        'bidAmount': bidAmount,
        'trickPlays': trickPlays.map((play) => play.toJson()).toList(),
        'firstPlayerIndex': firstPlayerIndex,
        'completedTricks': completedTricks,
        'biddingTeamTricks': biddingTeamTricks,
        'isRoundScored': isRoundScored,
        'sixteenCallStatus': sixteenCallStatus,
        'sixteenCompletedTricks': sixteenCompletedTricks,
        'sixteenBiddingTeamTricks': sixteenBiddingTeamTricks,
        'sixteenLastTrickWinnerIndex': sixteenLastTrickWinnerIndex,
        'sixteenCallerIndex': sixteenCallerIndex,
        'sixteenBiddingTeamPoints': sixteenBiddingTeamPoints,
        'sixteenOpposingTeamPoints': sixteenOpposingTeamPoints,
        'redealShouldRedeal': redealShouldRedeal,
        'redealReasons': redealReasons,
        'redealDealerIndex': redealDealerIndex,
      };

  factory GameStateSnapshot.fromJson(Map<String, dynamic> json) {
    final version = _intValue(json, 'version', 1);
    if (version != 1) {
      throw FormatException('Unsupported saved game version: $version');
    }

    final rawHands = json['hands'] as List? ?? const [];
    final rawDeck = json['originalDeck'] as List? ?? const [];
    final rawPlays = json['trickPlays'] as List? ?? const [];
    final playerCount = json['playerCount'] as int?;
    if (playerCount != null && playerCount != 4 && playerCount != 6) {
      throw FormatException('Unsupported saved player count: $playerCount');
    }
    if (playerCount != null && rawHands.isNotEmpty &&
        rawHands.length != playerCount) {
      throw FormatException(
        'Saved hand count does not match player count.',
      );
    }
    for (final value in rawPlays) {
      if (value is! Map) {
        throw const FormatException('Invalid trick play in saved game.');
      }
      final play = Map<String, dynamic>.from(value);
      if (play['playerIndex'] is! int || play['card'] is! Map) {
        throw const FormatException('Invalid trick play in saved game.');
      }
    }
    final biddingTeam = json['biddingTeam'];
    if ((biddingTeam != null && biddingTeam is! int) ||
        (biddingTeam is int && biddingTeam != 0 && biddingTeam != 1)) {
      throw const FormatException('Invalid saved bidding team.');
    }
    final bidAmount = json['bidAmount'];
    if (bidAmount != null &&
        (bidAmount is! int || bidAmount < 4 || bidAmount > 8)) {
      throw const FormatException('Invalid saved bid amount.');
    }
    const sixteenStatuses = {
      'notCalled', 'inProgress', 'passed', 'succeeded', 'failed',
    };
    final sixteenStatus = json['sixteenCallStatus'];
    if (sixteenStatus != null &&
        (sixteenStatus is! String ||
            !sixteenStatuses.contains(sixteenStatus))) {
      throw const FormatException('Invalid saved 16-call status.');
    }

    final completedTricks = _intValue(json, 'completedTricks');
    final biddingTeamTricks = _intValue(json, 'biddingTeamTricks');
    if (completedTricks < 0 || completedTricks > 8 ||
        biddingTeamTricks < 0 || biddingTeamTricks > completedTricks) {
      throw const FormatException('Invalid saved trick counters.');
    }
    if (playerCount != null) {
      final indexedPlayers = <int>[
        _intValue(json, 'dealerIndex'),
        if (json['firstPlayerIndex'] is int)
          json['firstPlayerIndex'] as int,
        if (json['sixteenLastTrickWinnerIndex'] is int)
          json['sixteenLastTrickWinnerIndex'] as int,
        if (json['sixteenCallerIndex'] is int)
          json['sixteenCallerIndex'] as int,
        ...rawPlays.map((value) =>
            Map<String, dynamic>.from(value as Map)['playerIndex'] as int),
      ];
      if (indexedPlayers.any((index) => index < 0 || index >= playerCount)) {
        throw const FormatException('Saved player index is out of range.');
      }
    }
    final sixteenCompletedTricks =
        _intValue(json, 'sixteenCompletedTricks');
    final sixteenBiddingTeamTricks =
        _intValue(json, 'sixteenBiddingTeamTricks');
    final sixteenBiddingTeamPoints =
        _intValue(json, 'sixteenBiddingTeamPoints');
    final sixteenOpposingTeamPoints =
        _intValue(json, 'sixteenOpposingTeamPoints');
    if (sixteenCompletedTricks < 0 || sixteenCompletedTricks > 8 ||
        sixteenBiddingTeamTricks < 0 ||
        sixteenBiddingTeamTricks > sixteenCompletedTricks) {
      throw const FormatException('Invalid saved 16-call trick counters.');
    }
    final hasSixteenCallState = const [
      'sixteenCallStatus',
      'sixteenCompletedTricks',
      'sixteenBiddingTeamTricks',
      'sixteenLastTrickWinnerIndex',
      'sixteenCallerIndex',
      'sixteenBiddingTeamPoints',
      'sixteenOpposingTeamPoints',
    ].every(json.containsKey);

    // For bids that support 16-call, the duplicated round and rule
    // counters must describe the same completed tricks. A mismatched save
    // could otherwise restore a clean-sweep opportunity from stale counters.
    if (hasSixteenCallState &&
        bidAmount is int &&
        bidAmount >= 4 &&
        bidAmount <= 7 &&
        (sixteenCompletedTricks != completedTricks ||
            sixteenBiddingTeamTricks != biddingTeamTricks)) {
      throw const FormatException(
        'Saved 16-call counters do not match round counters.',
      );
    }
    if (sixteenBiddingTeamPoints.abs() > 16 ||
        sixteenOpposingTeamPoints.abs() > 16 ||
        sixteenBiddingTeamPoints != -sixteenOpposingTeamPoints) {
      throw const FormatException('Invalid saved 16-call score result.');
    }

    // A score delta is only applied when a called 16 succeeds or fails.
    // Pending and unavailable calls must never restore with a pre-awarded
    // result, even if the two team deltas are perfectly opposite.
    if ((sixteenStatus == 'notCalled' || sixteenStatus == 'inProgress') &&
        (sixteenBiddingTeamPoints != 0 || sixteenOpposingTeamPoints != 0)) {
      throw const FormatException(
        'Unresolved 16-call state cannot contain a score result.',
      );
    }
    // A current-format save cannot remain undecided after the bidding
    // team has reached its exact bid with a clean sweep. The qualifying
    // trick must have triggered CALL 16/PASS before another trick was played.
    // Legacy saves are handled separately by restoreSnapshot's fail-closed
    // migration path and are not rejected by this current-format check.
    if (hasSixteenCallState &&
        sixteenStatus == 'notCalled' &&
        bidAmount is int &&
        bidAmount >= 4 &&
        bidAmount <= 7 &&
        completedTricks >= bidAmount &&
        biddingTeamTricks == completedTricks) {
      throw const FormatException(
        'Unresolved 16-call opportunity in saved game.',
      );
    }

    if (sixteenStatus == 'inProgress' &&
        (sixteenCompletedTricks == 0 ||
            sixteenCompletedTricks >= 8 ||
            sixteenBiddingTeamTricks != sixteenCompletedTricks ||
            biddingTeam == null ||
            json['bidAmount'] is! int ||
            (json['bidAmount'] as int) < 4 ||
            (json['bidAmount'] as int) > 7 ||
            json['sixteenCallerIndex'] is! int ||
            json['sixteenLastTrickWinnerIndex'] is! int ||
            json['sixteenCallerIndex'] !=
                json['sixteenLastTrickWinnerIndex'] ||
            (json['sixteenCallerIndex'] as int) % 2 != biddingTeam)) {
      throw const FormatException('Inconsistent saved 16-call state.');
    }
    if (sixteenStatus == 'passed' &&
        (bidAmount is! int ||
            bidAmount < 4 ||
            bidAmount > 7 ||
            biddingTeam is! int ||
            completedTricks < bidAmount ||
            biddingTeamTricks < bidAmount ||
            sixteenCompletedTricks != completedTricks ||
            sixteenBiddingTeamTricks != biddingTeamTricks ||
            json['sixteenCallerIndex'] != null ||
            sixteenBiddingTeamPoints != 0 ||
            sixteenOpposingTeamPoints != 0)) {
      throw const FormatException('Invalid passed 16-call state.');
    }

    if (sixteenStatus == 'succeeded' &&
        (bidAmount is! int ||
            bidAmount < 4 ||
            bidAmount > 7 ||
            biddingTeam is! int ||
            completedTricks != 8 ||
            biddingTeamTricks != 8 ||
            sixteenCompletedTricks != 8 ||
            sixteenBiddingTeamTricks != 8 ||
            json['sixteenCallerIndex'] is! int ||
            (json['sixteenCallerIndex'] as int) % 2 != biddingTeam ||
            json['sixteenLastTrickWinnerIndex'] is! int ||
            (json['sixteenLastTrickWinnerIndex'] as int) % 2 != biddingTeam ||
            sixteenBiddingTeamPoints != 16 ||
            sixteenOpposingTeamPoints != -16)) {
      throw const FormatException('Invalid successful 16-call result.');
    }
    if (sixteenStatus == 'failed' &&
        (bidAmount is! int ||
            bidAmount < 4 ||
            bidAmount > 7 ||
            biddingTeam is! int ||
            completedTricks != bidAmount + 1 ||
            biddingTeamTricks != bidAmount ||
            sixteenCompletedTricks != completedTricks ||
            sixteenBiddingTeamTricks != bidAmount ||
            json['sixteenCallerIndex'] is! int ||
            (json['sixteenCallerIndex'] as int) % 2 != biddingTeam ||
            json['sixteenLastTrickWinnerIndex'] is! int ||
            (json['sixteenLastTrickWinnerIndex'] as int) % 2 == biddingTeam ||
            sixteenBiddingTeamPoints != -16 ||
            sixteenOpposingTeamPoints != 16)) {
      throw const FormatException('Invalid failed 16-call result.');
    }

    return GameStateSnapshot(
      version: version,
      dealerIndex: _intValue(json, 'dealerIndex'),
      dealerAdvanced: _boolValue(json, 'dealerAdvanced'),
      teamAScore: _intValue(json, 'teamAScore'),
      teamBScore: _intValue(json, 'teamBScore'),
      playerCount: playerCount,
      originalDeck: rawDeck
          .map((value) => _cardFromJson(
                Map<String, dynamic>.from(value as Map),
              ))
          .toList(),
      hands: rawHands
          .map((hand) => (hand as List)
              .map((value) => _cardFromJson(
                    Map<String, dynamic>.from(value as Map),
                  ))
              .toList())
          .toList(),
      trumpSuit: _suitFromName(json['trumpSuit'] as String?),
      lorisTrump: _boolValue(json, 'lorisTrump'),
      biddingTeam: json['biddingTeam'] as int?,
      bidAmount: json['bidAmount'] as int?,
      trickPlays: rawPlays
          .map((value) => SnapshotTrickPlay.fromJson(
                Map<String, dynamic>.from(value as Map),
              ))
          .toList(),
      firstPlayerIndex: json['firstPlayerIndex'] as int?,
      completedTricks: completedTricks,
      biddingTeamTricks: biddingTeamTricks,
      isRoundScored: _boolValue(json, 'isRoundScored'),
      sixteenCallStatus:
          json['sixteenCallStatus'] as String? ?? 'notCalled',
      sixteenCompletedTricks:
          _intValue(json, 'sixteenCompletedTricks'),
      sixteenBiddingTeamTricks:
          _intValue(json, 'sixteenBiddingTeamTricks'),
      sixteenLastTrickWinnerIndex:
          json['sixteenLastTrickWinnerIndex'] as int?,
      sixteenCallerIndex: json['sixteenCallerIndex'] as int?,
      sixteenBiddingTeamPoints:
          _intValue(json, 'sixteenBiddingTeamPoints'),
      sixteenOpposingTeamPoints:
          _intValue(json, 'sixteenOpposingTeamPoints'),
      hasSixteenCallState: hasSixteenCallState,
      redealShouldRedeal: _boolValue(json, 'redealShouldRedeal'),
      redealReasons: (json['redealReasons'] as List? ?? const [])
          .map((value) => value.toString())
          .toList(),
      redealDealerIndex: json['redealDealerIndex'] as int?,
    );
  }

  static Map<String, dynamic> _cardToJson(Card card) => {
        'isLoris': card.isLoris,
        'suit': card.suit?.name,
        'rank': card.rank,
        'replacesRank': card.replacesRank,
      };

  static Card _cardFromJson(Map<String, dynamic> json) {
    if (json['isLoris'] == true) {
      return Card.loris(replacesRank: json['replacesRank'] as int?);
    }

    final suit = _suitFromName(json['suit'] as String?);
    final rank = json['rank'] as int?;

    if (suit == null || rank == null) {
      throw const FormatException('Invalid card in saved game.');
    }

    return Card.normal(suit: suit, rank: rank);
  }

  static Suit? _suitFromName(String? name) {
    if (name == null) return null;

    for (final suit in Suit.values) {
      if (suit.name == name) return suit;
    }

    throw FormatException('Unknown suit: $name');
  }

  static int _intValue(
    Map<String, dynamic> json,
    String key, [
    int fallback = 0,
  ]) =>
      json[key] as int? ?? fallback;

  static bool _boolValue(
    Map<String, dynamic> json,
    String key, [
    bool fallback = false,
  ]) =>
      json[key] as bool? ?? fallback;
}

class SnapshotTrickPlay {
  const SnapshotTrickPlay({
    required this.playerIndex,
    required this.card,
  });

  final int playerIndex;
  final Card card;

  Map<String, dynamic> toJson() => {
        'playerIndex': playerIndex,
        'card': GameStateSnapshot._cardToJson(card),
      };

  factory SnapshotTrickPlay.fromJson(Map<String, dynamic> json) {
    final card = json['card'];

    if (card is! Map) {
      throw const FormatException('Invalid played card in saved game.');
    }

    return SnapshotTrickPlay(
      playerIndex: json['playerIndex'] as int,
      card: GameStateSnapshot._cardFromJson(
        Map<String, dynamic>.from(card),
      ),
    );
  }
}
