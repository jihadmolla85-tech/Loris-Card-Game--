
import '../models/loris_card.dart';

class TrickPlay {
  final int playerIndex;
  final Card card;

  const TrickPlay({
    required this.playerIndex,
    required this.card,
  });
}

class TrickEngine {
  final List<List<Card>> hands;
  final int playerCount;
  final int dealerIndex;
  final Suit trumpSuit;
  /// When true, the special LORIS card is the selected trump option;
  /// ordinary suits do not trump one another in this mode.
  final bool lorisTrump;

  final List<TrickPlay> plays = [];

  int completedTricks;

  late int _firstPlayerIndex;

  TrickEngine({
    required this.hands,
    required this.dealerIndex,
    required this.trumpSuit,
    this.lorisTrump = false,
    this.completedTricks = 0,
    List<TrickPlay> initialPlays = const [],
    int? restoredFirstPlayerIndex,
  }) : playerCount = hands.length {
    if (playerCount != 4 && playerCount != 6) {
      throw ArgumentError('Player count must be 4 or 6.');
    }

    if (dealerIndex < 0 || dealerIndex >= playerCount) {
      throw ArgumentError('Invalid dealer index.');
    }

    if (completedTricks < 0 || completedTricks > 8) {
      throw ArgumentError('Invalid completed trick count.');
    }

    _firstPlayerIndex =
        restoredFirstPlayerIndex ?? (dealerIndex + 1) % playerCount;

    if (_firstPlayerIndex < 0 || _firstPlayerIndex >= playerCount) {
      throw ArgumentError('Invalid first player index.');
    }

    if (initialPlays.length >= playerCount) {
      throw ArgumentError('Invalid initial trick plays.');
    }

    final playedByPlayers = <int>{};

    for (var i = 0; i < initialPlays.length; i++) {
      final play = initialPlays[i];
      final expectedPlayer =
          (_firstPlayerIndex + i) % playerCount;

      if (play.playerIndex != expectedPlayer) {
        throw ArgumentError('Invalid restored trick play order.');
      }

      if (!playedByPlayers.add(play.playerIndex)) {
        throw ArgumentError('A player cannot play twice in one trick.');
      }
    }

    for (var i = 0; i < playerCount; i++) {
      final expectedHandSize =
          8 - completedTricks - (playedByPlayers.contains(i) ? 1 : 0);

      if (hands[i].length != expectedHandSize) {
        throw ArgumentError('Invalid hand size for player $i.');
      }
    }

    plays.addAll(initialPlays);
  }

  int get firstPlayerIndex => _firstPlayerIndex;

  int get currentPlayerIndex =>
      (_firstPlayerIndex + plays.length) % playerCount;

  bool get isComplete => plays.length == playerCount;

  Suit? get ledSuit {
    if (plays.isEmpty) return null;

    final firstCard = plays.first.card;

    // LORIS প্রথমে খেললে Spades স্যুট ধরা হবে।
    return firstCard.isLoris ? Suit.spades : firstCard.suit;
  }

  /// Returns every card the player is allowed to play on this turn.
  ///
  /// Follow-suit is the only compulsory rule. LORIS is always playable.
  /// When a player is void in the led suit, they may discard any card;
  /// neither trumping nor overtrumping is mandatory.
  List<Card> legalCardsFor(int playerIndex) {
    if (isComplete) {
      throw StateError('Trick is already complete.');
    }
    if (playerIndex != currentPlayerIndex) {
      throw StateError('It is not this player’s turn.');
    }

    final hand = hands[playerIndex];
    final lorisCards = hand.where((card) => card.isLoris).toList();
    final currentLedSuit = ledSuit;

    if (currentLedSuit == null) {
      return List.unmodifiable(hand);
    }

    final ledSuitCards = hand
        .where((card) => !card.isLoris && card.suit == currentLedSuit)
        .toList();

    if (ledSuitCards.isNotEmpty) {
      return List.unmodifiable([...ledSuitCards, ...lorisCards]);
    }

    // Void in the led suit: no forced trump or overtrump.
    return List.unmodifiable(hand);
  }

  void playCard(int playerIndex, Card card) {
    final legalCards = legalCardsFor(playerIndex);
    if (!legalCards.contains(card)) {
      throw ArgumentError('This card cannot be played under LORIS rules.');
    }

    final hand = hands[playerIndex];
    hand.remove(card);
    plays.add(TrickPlay(playerIndex: playerIndex, card: card));
  }

  /// The provisional winner among cards already played in this trick.
  ///
  /// This is useful to a player deciding whether to overtake an existing play;
  /// it is not a promise that later players cannot beat the current leader.
  int get currentWinnerIndex {
    if (plays.isEmpty) {
      throw StateError('No cards have been played in this trick.');
    }
    return _winnerForPlays(plays);
  }

  /// Returns the provisional winner if the current player plays [card].
  ///
  /// The card must be legal now. The same comparison routine is used by the
  /// completed-trick result, preventing AI and rules-engine ranking from
  /// drifting apart.
  int currentWinnerIfPlayed(int playerIndex, Card card) {
    if (isComplete) {
      throw StateError('Trick is already complete.');
    }
    if (playerIndex != currentPlayerIndex) {
      throw StateError('It is not this player’s turn.');
    }
    if (!legalCardsFor(playerIndex).contains(card)) {
      throw ArgumentError('This card cannot be played under LORIS rules.');
    }

    return _winnerForPlays([
      ...plays,
      TrickPlay(playerIndex: playerIndex, card: card),
    ]);
  }

  int get winnerIndex {
    if (!isComplete) {
      throw StateError('Trick is not complete.');
    }
    return _winnerForPlays(plays);
  }

  int _winnerForPlays(List<TrickPlay> trickPlays) {
    final lorisPlay = trickPlays.where((play) => play.card.isLoris).firstOrNull;
    if (lorisPlay != null) {
      return lorisPlay.playerIndex;
    }

    final firstCard = trickPlays.first.card;
    final currentLedSuit = firstCard.isLoris ? Suit.spades : firstCard.suit;
    final ledSuitPlays = trickPlays
        .where((play) => play.card.suit == currentLedSuit)
        .toList();

    if (lorisTrump) {
      // LORIS is the only trump in this mode. If it was not played, the
      // highest card of the led suit wins; off-suit honours cannot overtake.
      return _highestRankPlay(ledSuitPlays).playerIndex;
    }

    final trumpPlays = trickPlays
        .where((play) => play.card.suit == trumpSuit)
        .toList();
    if (trumpPlays.isNotEmpty) {
      return _highestRankPlay(trumpPlays).playerIndex;
    }

    return _highestRankPlay(ledSuitPlays).playerIndex;
  }

  TrickPlay _highestRankPlay(List<TrickPlay> candidates) {
    return candidates.reduce((a, b) {
      final aRank = a.card.rank ?? 0;
      final bRank = b.card.rank ?? 0;
      return bRank > aRank ? b : a;
    });
  }

  void resetTrick({int? nextLeaderIndex}) {
    if (!isComplete) {
      throw StateError('Cannot reset an incomplete trick.');
    }

    final leader = nextLeaderIndex ?? winnerIndex;

    if (leader < 0 || leader >= playerCount) {
      throw ArgumentError('Invalid next leader index.');
    }

    completedTricks++;
    _firstPlayerIndex = leader;
    plays.clear();
  }
}
