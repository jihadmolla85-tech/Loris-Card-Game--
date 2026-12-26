import 'package:flutter_test/flutter_test.dart';
import 'package:loris_card_game/game/engine/sixteen_call_engine.dart';

void main() {
  group('LORIS 16 Call Engine', () {
    late SixteenCallEngine engine;

    SixteenCallEngine createEngine({
      int bid = 4,
      int team = 0,
      int players = 4,
    }) {
      return SixteenCallEngine(
        playerCount: players,
        biddingTeam: team,
        bidAmount: bid,
      );
    }

    void winFirstFour(SixteenCallEngine game) {
      game.recordTrickWinner(0);
      game.recordTrickWinner(2);
      game.recordTrickWinner(0);
      game.recordTrickWinner(2);
    }

    test('Allows bids 4 to 7', () {
      for (var bid = 4; bid <= 7; bid++) {
        expect(
          () => createEngine(bid: bid),
          returnsNormally,
        );
      }
    });

    test('Rejects bid 8 for 16 Call', () {
      expect(
        () => createEngine(bid: 8),
        throwsArgumentError,
      );
    });

    test('Rejects invalid bid', () {
      expect(
        () => createEngine(bid: 3),
        throwsArgumentError,
      );
    });

    test('Allows 4 and 6 player games', () {
      expect(
        () => createEngine(players: 4),
        returnsNormally,
      );
      expect(
        () => createEngine(players: 6),
        returnsNormally,
      );
    });

    test('Requires bidding team to reach its bid', () {
      engine = createEngine(bid: 5);
      winFirstFour(engine);

      expect(engine.canCall, isFalse);
      expect(
        () => engine.call16(callerPlayerIndex: 2),
        throwsStateError,
      );
    });

    test('Allows 16 Call immediately after reaching the bid without losing a trick', () {
      engine = createEngine();
      winFirstFour(engine);
      expect(engine.canCall, isTrue);
    });

    test('requires CALL 16 or PASS before the next trick can be recorded', () {
      engine = createEngine();
      winFirstFour(engine);

      expect(
        () => engine.recordTrickWinner(0),
        throwsStateError,
      );

      engine.pass16(passerPlayerIndex: 2);
      expect(
        () => engine.recordTrickWinner(0),
        returnsNormally,
      );
    });

    test('PASS permanently closes the 16-call window without ending the round', () {
      engine = createEngine();
      winFirstFour(engine);

      engine.pass16(passerPlayerIndex: 2);

      expect(engine.status, SixteenCallStatus.passed);
      expect(engine.canCall, isFalse);
      expect(engine.isRoundEnded, isFalse);

      engine.recordTrickWinner(0);

      expect(engine.status, SixteenCallStatus.passed);
      expect(engine.canCall, isFalse);
      expect(engine.isRoundEnded, isFalse);
    });

    test('Only the qualifying trick winner may pass 16', () {
      engine = createEngine();
      winFirstFour(engine);

      expect(
        () => engine.pass16(passerPlayerIndex: 0),
        throwsStateError,
      );
      expect(engine.canCall, isTrue);
    });

    test('Disables 16 Call if opponents have won any trick', () {
      engine = createEngine();
      engine.recordTrickWinner(0);
      engine.recordTrickWinner(1);
      engine.recordTrickWinner(2);
      engine.recordTrickWinner(0);
      engine.recordTrickWinner(2);
      expect(engine.biddingTeamTricks, 4);
      expect(engine.canCall, isFalse);
      expect(() => engine.call16(callerPlayerIndex: 2), throwsStateError);
    });

    test('Only previous trick winner can call', () {
      engine = createEngine();
      winFirstFour(engine);

      expect(engine.canCall, isTrue);
      expect(
        () => engine.call16(callerPlayerIndex: 0),
        throwsStateError,
      );
    });

    test('Only bidding team member can call', () {
      engine = createEngine(team: 1);

      engine.recordTrickWinner(1);
      engine.recordTrickWinner(3);
      engine.recordTrickWinner(1);
      engine.recordTrickWinner(3);

      expect(engine.canCall, isTrue);
      expect(
        () => engine.call16(callerPlayerIndex: 0),
        throwsStateError,
      );
    });

    test('Previous trick winner can make 16 Call', () {
      engine = createEngine();
      winFirstFour(engine);

      engine.call16(callerPlayerIndex: 2);

      expect(
        engine.status,
        SixteenCallStatus.inProgress,
      );
    });

    test('Winning all remaining tricks succeeds', () {
      engine = createEngine();
      winFirstFour(engine);
      engine.call16(callerPlayerIndex: 2);

      // Four tricks have already been completed; four remain.
      engine.recordTrickWinner(0);
      engine.recordTrickWinner(2);
      engine.recordTrickWinner(0);
      engine.recordTrickWinner(2);

      expect(
        engine.status,
        SixteenCallStatus.succeeded,
      );
      expect(engine.biddingTeamPoints, 16);
      expect(engine.opposingTeamPoints, -16);
      expect(engine.isRoundEnded, isTrue);
    });

    test('Losing one trick ends round immediately', () {
      engine = createEngine();
      winFirstFour(engine);
      engine.call16(callerPlayerIndex: 2);

      engine.recordTrickWinner(1);

      expect(
        engine.status,
        SixteenCallStatus.failed,
      );
      expect(engine.biddingTeamPoints, -16);
      expect(engine.opposingTeamPoints, 16);
      expect(engine.isRoundEnded, isTrue);
    });

    test('Cannot play after failed 16 Call', () {
      engine = createEngine();
      winFirstFour(engine);
      engine.call16(callerPlayerIndex: 2);
      engine.recordTrickWinner(1);

      expect(
        () => engine.recordTrickWinner(0),
        throwsStateError,
      );
    });

    test('Cannot call after all 8 tricks', () {
      engine = createEngine();

      for (var i = 0; i < 8; i++) {
        engine.recordTrickWinner(0);
        if (engine.canCall) {
          engine.pass16(passerPlayerIndex: 0);
        }
      }

      expect(
        () => engine.call16(callerPlayerIndex: 0),
        throwsStateError,
      );
    });

    test('Rejects invalid player index', () {
      engine = createEngine();

      expect(
        () => engine.recordTrickWinner(4),
        throwsArgumentError,
      );
    });

    test('Rejects a second 16 Call', () {
      engine = createEngine();
      winFirstFour(engine);
      engine.call16(callerPlayerIndex: 2);

      expect(
        () => engine.call16(callerPlayerIndex: 2),
        throwsStateError,
      );
    });

    test('four-player Team B cannot regain CALL 16 after an opponent trick', () {
      engine = createEngine(team: 1);

      // Team A takes the opening trick. Team B then reaches its four-trick
      // contract, but the one-opponent-trick rule remains permanently active.
      for (final winner in [0, 1, 3, 1, 3]) {
        engine.recordTrickWinner(winner);
      }

      // The fifth trick is the exact-bid boundary; no prompt may appear.
      expect(engine.completedTricks, 5);
      expect(engine.biddingTeamTricks, 4);
      expect(engine.canCall, isFalse);
      expect(
        () => engine.call16(callerPlayerIndex: 1),
        throwsStateError,
      );
      expect(engine.status, SixteenCallStatus.notCalled);
    });

    test('offers the exact-bid call in a six-player game for team B', () {
      engine = createEngine(players: 6, team: 1);

      // Team B occupies odd seats in the six-player A-B-A-B-A-B layout.
      for (final winner in [1, 3, 5, 1]) {
        engine.recordTrickWinner(winner);
      }

      expect(engine.completedTricks, 4);
      expect(engine.biddingTeamTricks, 4);
      expect(engine.canCall, isTrue);

      // No extra trick is required after the bid is reached.
      engine.call16(callerPlayerIndex: 1);
      expect(engine.status, SixteenCallStatus.inProgress);

      engine.recordTrickWinner(0);

      expect(engine.status, SixteenCallStatus.failed);
      expect(engine.biddingTeamPoints, -16);
      expect(engine.opposingTeamPoints, 16);
    });

    test('four-player Team B can call at the exact bid and win all remaining tricks', () {
      engine = createEngine(team: 1);

      // In a four-player A-B-A-B layout, odd player indices are Team B.
      for (final winner in [1, 3, 1, 3]) {
        engine.recordTrickWinner(winner);
      }

      expect(engine.completedTricks, 4);
      expect(engine.biddingTeamTricks, 4);
      expect(engine.canCall, isTrue);

      // The last-trick winner alone is allowed to make the call.
      engine.call16(callerPlayerIndex: 3);
      for (final winner in [1, 3, 1, 3]) {
        engine.recordTrickWinner(winner);
      }

      expect(engine.status, SixteenCallStatus.succeeded);
      expect(engine.biddingTeamPoints, 16);
      expect(engine.opposingTeamPoints, -16);
      expect(engine.isRoundEnded, isTrue);
    });

    test('six-player Team B cannot call after any opponent trick', () {
      engine = createEngine(players: 6, team: 1);

      // One Team A trick permanently invalidates the all-tricks condition.
      // Team B subsequently reaches four tricks, but must not regain CALL 16.
      for (final winner in [0, 1, 3, 5, 1]) {
        engine.recordTrickWinner(winner);
      }

      expect(engine.completedTricks, 5);
      expect(engine.biddingTeamTricks, 4);
      expect(engine.canCall, isFalse);
      expect(
        () => engine.call16(callerPlayerIndex: 1),
        throwsStateError,
      );
      expect(engine.status, SixteenCallStatus.notCalled);
    });
    test('bid of seven opens the one-trick 16-call window immediately', () {
      engine = createEngine(bid: 7);
      for (final winner in [0, 2, 0, 2, 0, 2, 0]) {
        engine.recordTrickWinner(winner);
      }

      expect(engine.completedTricks, 7);
      expect(engine.biddingTeamTricks, 7);
      expect(engine.canCall, isTrue);
      engine.call16(callerPlayerIndex: 0);
      engine.recordTrickWinner(2);

      expect(engine.status, SixteenCallStatus.succeeded);
      expect(engine.biddingTeamPoints, 16);
      expect(engine.opposingTeamPoints, -16);
    });

    test('bid of seven fails immediately if the final trick is lost', () {
      engine = createEngine(bid: 7);
      for (final winner in [0, 2, 0, 2, 0, 2, 0]) {
        engine.recordTrickWinner(winner);
      }

      expect(engine.canCall, isTrue);
      engine.call16(callerPlayerIndex: 0);
      engine.recordTrickWinner(1);

      expect(engine.status, SixteenCallStatus.failed);
      expect(engine.biddingTeamPoints, -16);
      expect(engine.opposingTeamPoints, 16);
      expect(engine.isRoundEnded, isTrue);
    });


    test('six-player Team A cannot regain CALL 16 after an opponent trick', () {
      engine = createEngine(players: 6, team: 0);

      // Team B wins first; Team A later reaches its four-trick bid.
      for (final winner in [1, 0, 2, 4, 0, 1]) {
        engine.recordTrickWinner(winner);
      }

      expect(engine.completedTricks, 6);
      expect(engine.biddingTeamTricks, 4);
      expect(engine.canCall, isFalse);
      expect(
        () => engine.call16(callerPlayerIndex: 2),
        throwsStateError,
      );
      expect(engine.status, SixteenCallStatus.notCalled);
    });

  });
}
