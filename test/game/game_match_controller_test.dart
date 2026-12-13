
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:loris_card_game/game/engine/game_match_controller.dart';
import 'package:loris_card_game/game/engine/sixteen_call_engine.dart';
import 'package:loris_card_game/game/engine/match_score_engine.dart';
import 'package:loris_card_game/game/engine/bid_scoring_engine.dart';
import 'package:loris_card_game/game/engine/deal_controller.dart';
import 'package:loris_card_game/game/engine/deck_shuffle_engine.dart';
import 'package:loris_card_game/game/engine/deck_validation_engine.dart';
import 'package:loris_card_game/game/engine/redeal_controller.dart';
import 'package:loris_card_game/game/engine/redeal_validation_engine.dart';
import 'package:loris_card_game/game/models/loris_card.dart';
import 'package:loris_card_game/game/engine/game_state_snapshot.dart';

void main() {
  group('LORIS Game Match Controller', () {
    late MatchScoreEngine matchScore;
    late BidScoringEngine bidScore;
    late GameMatchController match;

    List<List<Card>> createHands({
      bool teamBWins = false,
    }) {
      return List.generate(4, (player) {
        return List.generate(8, (i) {
          final rank = teamBWins
              ? (player == 3 ? 14 - i : 7 + i)
              : (player == 0 ? 14 - i : 7 + i);

          return Card.normal(
            suit: Suit.clubs,
            rank: rank,
          );
        });
      });
    }

    List<Card> createDeck() {
      final ranks = List.generate(8, (i) => i + 7);

      return [
        for (final suit in Suit.values)
          for (final rank in ranks)
            if (!(suit == Suit.spades && rank == 7))
              Card.normal(suit: suit, rank: rank),
        Card.loris(replacesRank: 7),
      ];
    }

    List<Card> createSixPlayerDeck() {
      final ranks = List.generate(12, (i) => i + 3);

      return [
        for (final suit in Suit.values)
          for (final rank in ranks)
            if (!(suit == Suit.spades && rank == 3))
              Card.normal(suit: suit, rank: rank),
        Card.loris(replacesRank: 3),
      ];
    }

    setUp(() {
      matchScore = MatchScoreEngine();
      bidScore = BidScoringEngine();

      match = GameMatchController(
        initialDealerIndex: 3,
        matchScoreEngine: matchScore,
        bidScoringEngine: bidScore,
        dealController: DealController(
          shuffleEngine: DeckShuffleEngine(
            random: Random(42),
          ),
          redealController: RedealController(
            validationEngine: RedealValidationEngine(),
          ),
          deckValidationEngine: DeckValidationEngine(),
        ),
      );
    });

    void playOneTrick({bool autoPass = true}) {
      final round = match.currentRound;

      for (var i = 0; i < 4; i++) {
        final player = round.trickEngine.currentPlayerIndex;
        final card = round.trickEngine.hands[player].first;

        match.playCard(player, card);
      }

      match.completeTrick();

      // Keep these broad match lifecycle tests moving through optional 16-call
      // prompts; dedicated tests assert the call/pass behavior itself.
      final sixteen = round.sixteenCallEngine;
      if (autoPass && (sixteen?.canCall ?? false)) {
        round.pass16(
          passerPlayerIndex: sixteen!.lastTrickWinnerIndex!,
        );
      }
    }

    test('Starts with the initial dealer', () {
      expect(match.dealerIndex, 3);
      expect(match.hasStarted, isFalse);
      expect(match.nextPlayerIndex, isNull);
    });

    test('Starts a new round using the current dealer', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      expect(match.hasStarted, isTrue);
      expect(match.currentRound.dealerIndex, 3);
      expect(match.nextPlayerIndex, 0);
    });

    test('Prevents starting another round before current round ends', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      expect(
        () => match.startRound(
          hands: createHands(),
          trumpSuit: Suit.spades,
          biddingTeam: 0,
          bidAmount: 4,
        ),
        throwsStateError,
      );
    });

    test('Keeps the dealer when the dealer team score is below 1', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      for (var i = 0; i < 8; i++) {
        playOneTrick();
      }

      expect(match.dealerIndex, 3);
    });

    test('Rotates dealer when dealer team reaches at least 1 point', () {
      match.startRound(
        hands: createHands(teamBWins: true),
        trumpSuit: Suit.spades,
        biddingTeam: 1,
        bidAmount: 4,
      );

      for (var i = 0; i < 8; i++) {
        playOneTrick();
      }

      expect(matchScore.teamBScore, 4);
      expect(match.dealerIndex, 0);
    });

    test('Ends the match without advancing the dealer again', () {
      matchScore.teamAScore = -28;
      matchScore.teamBScore = 28;

      match.startRound(
        hands: createHands(teamBWins: true),
        trumpSuit: Suit.spades,
        biddingTeam: 1,
        bidAmount: 4,
      );

      for (var i = 0; i < 8; i++) {
        playOneTrick();
      }

      expect(match.isMatchOver, isTrue);
      expect(match.matchWinner, MatchWinner.teamB);
      expect(match.dealerIndex, 3);

      expect(
        () => match.startRound(
          hands: createHands(),
          trumpSuit: Suit.spades,
          biddingTeam: 0,
          bidAmount: 4,
        ),
        throwsStateError,
      );
    });

    test('Does not advance dealer more than once', () {
      match.startRound(
        hands: createHands(teamBWins: true),
        trumpSuit: Suit.spades,
        biddingTeam: 1,
        bidAmount: 4,
      );

      for (var i = 0; i < 8; i++) {
        playOneTrick();
      }

      expect(match.dealerIndex, 0);
    });

    test('Starts a round by dealing cards automatically', () {
      final hands = match.startRoundWithDeal(
        deck: createDeck(),
        playerCount: 4,
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      expect(hands.length, 4);
      expect(hands.every((hand) => hand.length == 8), isTrue);
      expect(match.hasStarted, isTrue);
      expect(match.currentRound.dealerIndex, 3);
      expect(match.nextPlayerIndex, 0);
    });

    test('Starts a six-player round by dealing cards automatically', () {
      final sixPlayerMatch = GameMatchController(
        initialDealerIndex: 5,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
        dealController: DealController(
          shuffleEngine: DeckShuffleEngine(
            random: Random(42),
          ),
          redealController: RedealController(
            validationEngine: RedealValidationEngine(),
          ),
          deckValidationEngine: DeckValidationEngine(),
        ),
      );

      final hands = sixPlayerMatch.startRoundWithDeal(
        deck: createSixPlayerDeck(),
        playerCount: 6,
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      expect(hands.length, 6);
      expect(hands.every((hand) => hand.length == 8), isTrue);
      expect(sixPlayerMatch.hasStarted, isTrue);
      expect(sixPlayerMatch.currentRound.dealerIndex, 5);
      expect(sixPlayerMatch.nextPlayerIndex, 0);
    });

    test('Supports a six-player match', () {
      final sixPlayerMatch = GameMatchController(
        initialDealerIndex: 5,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
      );

      final hands = List.generate(
        6,
        (_) => List.generate(
          8,
          (i) => Card.normal(
            suit: Suit.clubs,
            rank: 7 + i,
          ),
        ),
      );

      sixPlayerMatch.startRound(
        hands: hands,
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      expect(sixPlayerMatch.currentRound.dealerIndex, 5);
      expect(sixPlayerMatch.nextPlayerIndex, 0);
    });

    test('Rejects an invalid player count', () {
      final invalidHands = List.generate(
        5,
        (_) => List.generate(
          8,
          (i) => Card.normal(
            suit: Suit.clubs,
            rank: 7 + i,
          ),
        ),
      );

      expect(
        () => match.startRound(
          hands: invalidHands,
          trumpSuit: Suit.spades,
          biddingTeam: 0,
          bidAmount: 4,
        ),
        throwsArgumentError,
      );
    });

    test('Redeals when everyone passes', () {
      final firstHands = match.startRoundWithDeal(
        deck: createDeck(),
        playerCount: 4,
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      final newHands = match.validateAndRedeal(
        everyonePassed: true,
        bidderHasTrumpSuit: true,
      );

      expect(newHands.length, 4);
      expect(newHands.every((hand) => hand.length == 8), isTrue);
      expect(match.dealerIndex, 3);
      expect(matchScore.teamAScore, 0);
      expect(matchScore.teamBScore, 0);
      expect(identical(firstHands, newHands), isFalse);
    });

    test('Keeps the same deal when redeal is not required', () {
      final hands = match.startRoundWithDeal(
        deck: createDeck(),
        playerCount: 4,
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      final result = match.validateAndRedeal(
        everyonePassed: false,
        bidderHasTrumpSuit: true,
      );

      expect(identical(result, hands), isTrue);
      expect(match.dealerIndex, 3);
    });

    test('Redeals when bidder has no trump suit', () {
      match.startRoundWithDeal(
        deck: createDeck(),
        playerCount: 4,
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      final newHands = match.validateAndRedeal(
        everyonePassed: false,
        bidderHasTrumpSuit: false,
      );

      expect(newHands.length, 4);
      expect(newHands.every((hand) => hand.length == 8), isTrue);
      expect(match.dealerIndex, 3);
    });

    test('Preserves legacy 16-call eligibility before the bid is reached', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      for (var i = 0; i < 2; i++) {
        playOneTrick();
      }

      final legacyJson = match.createSnapshot().toJson()
        ..remove('sixteenCallStatus')
        ..remove('sixteenCompletedTricks')
        ..remove('sixteenBiddingTeamTricks')
        ..remove('sixteenLastTrickWinnerIndex')
        ..remove('sixteenCallerIndex')
        ..remove('sixteenBiddingTeamPoints')
        ..remove('sixteenOpposingTeamPoints');
      final legacySnapshot = GameStateSnapshot.fromJson(legacyJson);

      final restored = GameMatchController(
        initialDealerIndex: legacySnapshot.dealerIndex,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
      );
      restored.restoreSnapshot(legacySnapshot);

      final sixteen = restored.currentRound.sixteenCallEngine!;
      expect(sixteen.status, SixteenCallStatus.notCalled);
      expect(sixteen.canCall, isFalse);
      expect(sixteen.completedTricks, 2);
      expect(sixteen.biddingTeamTricks, 2);

      for (var i = 0; i < 2; i++) {
        final round = restored.currentRound;
        for (var play = 0; play < 4; play++) {
          final player = round.trickEngine.currentPlayerIndex;
          final card = round.trickEngine.hands[player].first;
          restored.playCard(player, card);
        }
        restored.completeTrick();
      }

      expect(sixteen.completedTricks, 4);
      expect(sixteen.biddingTeamTricks, 4);
      expect(sixteen.canCall, isTrue);
      expect(sixteen.lastTrickWinnerIndex, 0);
    });

    test('Legacy save after an opponent trick never reopens 16-call window', () {
      final hands = <List<Card>>[
        [
          Card.normal(suit: Suit.clubs, rank: 7),
          Card.normal(suit: Suit.diamonds, rank: 14),
          Card.normal(suit: Suit.hearts, rank: 7),
          Card.normal(suit: Suit.spades, rank: 14),
          Card.normal(suit: Suit.clubs, rank: 13),
          Card.normal(suit: Suit.spades, rank: 11),
          Card.normal(suit: Suit.diamonds, rank: 10),
          Card.normal(suit: Suit.hearts, rank: 10),
        ],
        [
          Card.normal(suit: Suit.clubs, rank: 8),
          Card.normal(suit: Suit.diamonds, rank: 8),
          Card.normal(suit: Suit.hearts, rank: 8),
          Card.normal(suit: Suit.spades, rank: 10),
          Card.normal(suit: Suit.clubs, rank: 10),
          Card.normal(suit: Suit.spades, rank: 12),
          Card.normal(suit: Suit.diamonds, rank: 11),
          Card.normal(suit: Suit.hearts, rank: 11),
        ],
        [
          Card.normal(suit: Suit.clubs, rank: 9),
          Card.normal(suit: Suit.diamonds, rank: 9),
          Card.normal(suit: Suit.hearts, rank: 14),
          Card.normal(suit: Suit.spades, rank: 8),
          Card.normal(suit: Suit.clubs, rank: 11),
          Card.normal(suit: Suit.spades, rank: 13),
          Card.normal(suit: Suit.diamonds, rank: 12),
          Card.normal(suit: Suit.hearts, rank: 12),
        ],
        [
          Card.normal(suit: Suit.clubs, rank: 14),
          Card.normal(suit: Suit.diamonds, rank: 7),
          Card.normal(suit: Suit.hearts, rank: 9),
          Card.normal(suit: Suit.spades, rank: 9),
          Card.normal(suit: Suit.clubs, rank: 12),
          Card.loris(replacesRank: 7),
          Card.normal(suit: Suit.diamonds, rank: 13),
          Card.normal(suit: Suit.hearts, rank: 13),
        ],
      ];

      match.startRound(
        hands: hands,
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      // Team B takes the opening trick. The next four are won by team A,
      // so team A reaches its four-trick bid after five tricks in total.
      final openingRound = match.currentRound;
      for (var i = 0; i < 4; i++) {
        final player = openingRound.trickEngine.currentPlayerIndex;
        match.playCard(player, openingRound.trickEngine.hands[player].first);
      }
      expect(match.completeTrick(), 3);
      final legacyJson = match.createSnapshot().toJson()
        ..remove('sixteenCallStatus')
        ..remove('sixteenCompletedTricks')
        ..remove('sixteenBiddingTeamTricks')
        ..remove('sixteenLastTrickWinnerIndex')
        ..remove('sixteenCallerIndex')
        ..remove('sixteenBiddingTeamPoints')
        ..remove('sixteenOpposingTeamPoints');
      final legacySnapshot = GameStateSnapshot.fromJson(legacyJson);

      final restored = GameMatchController(
        initialDealerIndex: legacySnapshot.dealerIndex,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
      );
      restored.restoreSnapshot(legacySnapshot);

      final sixteen = restored.currentRound.sixteenCallEngine!;
      expect(sixteen.status, SixteenCallStatus.passed);
      expect(sixteen.canCall, isFalse);

      int playRestoredTrick() {
        final round = restored.currentRound;
        for (var i = 0; i < 4; i++) {
          final player = round.trickEngine.currentPlayerIndex;
          restored.playCard(player, round.trickEngine.hands[player].first);
        }
        return restored.completeTrick();
      }

      expect(playRestoredTrick(), 0);
      expect(playRestoredTrick(), 2);
      expect(playRestoredTrick(), 0);
      expect(playRestoredTrick(), 0);

      expect(restored.currentRound.completedTricks, 5);
      expect(restored.currentRound.biddingTeamTricks, 4);
      expect(sixteen.status, SixteenCallStatus.passed);
      expect(sixteen.canCall, isFalse);
      expect(restored.currentRound.isRoundEnded, isFalse);
    });

    test('Safely closes legacy 16-call state when trick history is missing', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      for (var i = 0; i < 4; i++) {
        playOneTrick(autoPass: i != 3);
      }

      expect(match.currentRound.sixteenCallEngine!.canCall, isTrue);

      final legacyJson = match.createSnapshot().toJson()
        ..remove('sixteenCallStatus')
        ..remove('sixteenCompletedTricks')
        ..remove('sixteenBiddingTeamTricks')
        ..remove('sixteenLastTrickWinnerIndex')
        ..remove('sixteenCallerIndex')
        ..remove('sixteenBiddingTeamPoints')
        ..remove('sixteenOpposingTeamPoints');
      final legacySnapshot = GameStateSnapshot.fromJson(legacyJson);
      expect(legacySnapshot.hasSixteenCallState, isFalse);

      final restored = GameMatchController(
        initialDealerIndex: legacySnapshot.dealerIndex,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
      );
      restored.restoreSnapshot(legacySnapshot);

      final sixteen = restored.currentRound.sixteenCallEngine!;
      expect(sixteen.status, SixteenCallStatus.passed);
      expect(sixteen.canCall, isFalse);
      expect(sixteen.completedTricks, 4);
      expect(sixteen.biddingTeamTricks, 4);
      expect(restored.currentRound.completedTricks, 4);
      expect(restored.currentRound.biddingTeamTricks, 4);
      expect(restored.currentRound.isRoundEnded, isFalse);
      expect(
        GameStateSnapshot.fromJson(restored.createSnapshot().toJson())
            .hasSixteenCallState,
        isTrue,
      );
    });

    test('Restores a passed 16-call window without reopening it', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      for (var i = 0; i < 3; i++) {
        playOneTrick();
      }
      // Keep the qualifying prompt open for the snapshot/restore assertion.
      playOneTrick(autoPass: false);

      expect(match.currentRound.sixteenCallEngine!.canCall, isTrue);
      match.pass16(passerPlayerIndex: 0);

      final snapshot = match.createSnapshot();
      final restored = GameMatchController(
        initialDealerIndex: snapshot.dealerIndex,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
      );
      restored.restoreSnapshot(snapshot);

      expect(
        restored.currentRound.sixteenCallEngine!.status,
        SixteenCallStatus.passed,
      );
      expect(restored.currentRound.sixteenCallEngine!.canCall, isFalse);
      expect(restored.currentRound.isRoundEnded, isFalse);
    });

    test('Restores a saved match in the middle of a trick', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      final round = match.currentRound;
      final player = round.trickEngine.currentPlayerIndex;
      final playedCard = round.trickEngine.hands[player].first;
      match.playCard(player, playedCard);

      final snapshot = match.createSnapshot();
      final restored = GameMatchController(
        initialDealerIndex: snapshot.dealerIndex,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
      );
      restored.restoreSnapshot(snapshot);

      expect(restored.currentRound.trickEngine.plays, hasLength(1));
      expect(
        restored.currentRound.trickEngine.currentPlayerIndex,
        (player + 1) % 4,
      );
      expect(
        restored.currentRound.trickEngine.hands[player].contains(playedCard),
        isFalse,
      );
    });

    test('Restores a saved match after the final trick of a round', () {
      match.startRound(
        hands: createHands(),
        trumpSuit: Suit.spades,
        biddingTeam: 0,
        bidAmount: 4,
      );

      for (var i = 0; i < 8; i++) {
        playOneTrick();
      }

      final snapshot = match.createSnapshot();
      expect(snapshot.completedTricks, 8);
      expect(snapshot.trickPlays, isEmpty);

      final restored = GameMatchController(
        initialDealerIndex: snapshot.dealerIndex,
        matchScoreEngine: MatchScoreEngine(),
        bidScoringEngine: BidScoringEngine(),
      );

      restored.restoreSnapshot(snapshot);

      expect(restored.hasStarted, isTrue);
      expect(restored.currentRound.isRoundEnded, isTrue);
      expect(restored.currentRound.completedTricks, 8);
      expect(restored.matchScoreEngine.teamAScore, 4);
      expect(restored.matchScoreEngine.teamBScore, -4);
    });

    test('rejects malformed direct snapshot before changing match scores', () {
      final invalid = GameStateSnapshot(
        dealerIndex: 0,
        dealerAdvanced: false,
        teamAScore: 99,
        teamBScore: -99,
        playerCount: 5,
        hands: List.generate(5, (_) => <Card>[]),
      );

      expect(() => match.restoreSnapshot(invalid), throwsFormatException);
      expect(matchScore.teamAScore, 0);
      expect(matchScore.teamBScore, 0);
      expect(match.hasStarted, isFalse);
    });

  });
}
