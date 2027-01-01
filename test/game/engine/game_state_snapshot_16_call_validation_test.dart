import 'package:flutter_test/flutter_test.dart';
import 'package:loris_card_game/game/engine/game_state_snapshot.dart';

Map<String, dynamic> validSave({
  String status = 'notCalled',
  int completed = 0,
  int biddingTricks = 0,
  int teamPoints = 0,
  int opponentPoints = 0,
  int roundCompleted = 0,
  int roundBiddingTricks = 0,
}) => {
      'version': 1,
      'dealerIndex': 0,
      'dealerAdvanced': false,
      'teamAScore': 0,
      'teamBScore': 0,
      'playerCount': 4,
      'hands': <dynamic>[],
      'originalDeck': <dynamic>[],
      'trickPlays': <dynamic>[],
      'completedTricks': roundCompleted,
      'biddingTeamTricks': roundBiddingTricks,
      'sixteenCallStatus': status,
      'sixteenCompletedTricks': completed,
      'sixteenBiddingTeamTricks': biddingTricks,
      // Include nullable keys too: their presence identifies a current-format
      // save. Omitting them intentionally exercises legacy-save migration.
      'sixteenLastTrickWinnerIndex': null,
      'sixteenCallerIndex': null,
      'sixteenBiddingTeamPoints': teamPoints,
      'sixteenOpposingTeamPoints': opponentPoints,
    };

void main() {
  group('GameStateSnapshot 16-call validation', () {
    test('rejects a bidding-team trick count above completed tricks', () {
      final json = validSave(completed: 2, biddingTricks: 3);
      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects non-opposite 16-call score results', () {
      final json = validSave(
        status: 'failed',
        completed: 5,
        biddingTricks: 4,
        teamPoints: -16,
        opponentPoints: -16,
      );
      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects a pending 16-call with a pre-awarded score', () {
      final json = validSave(
        status: 'inProgress',
        completed: 4,
        biddingTricks: 4,
        teamPoints: 16,
        opponentPoints: -16,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenLastTrickWinnerIndex'] = 2
        ..['sixteenCallerIndex'] = 2;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects a not-called state with a stale score result', () {
      final json = validSave(
        status: 'notCalled',
        completed: 2,
        biddingTricks: 1,
        teamPoints: -16,
        opponentPoints: 16,
      );

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects a successful call before all eight tricks finish', () {
      final json = validSave(
        status: 'succeeded',
        completed: 7,
        biddingTricks: 7,
        teamPoints: 16,
        opponentPoints: -16,
      );
      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects 16-call counters that diverge from round counters', () {
      final json = validSave(
        status: 'inProgress',
        completed: 4,
        biddingTricks: 4,
        roundCompleted: 3,
        roundBiddingTricks: 3,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenLastTrickWinnerIndex'] = 2
        ..['sixteenCallerIndex'] = 2;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects a save that skips the exact-bid 16-call decision', () {
      final json = validSave(
        status: 'notCalled',
        completed: 4,
        biddingTricks: 4,
        roundCompleted: 4,
        roundBiddingTricks: 4,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenLastTrickWinnerIndex'] = 2;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('allows a passed save after the exact-bid decision was resolved', () {
      final json = validSave(
        status: 'passed',
        completed: 5,
        biddingTricks: 5,
        roundCompleted: 5,
        roundBiddingTricks: 5,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenLastTrickWinnerIndex'] = 2;

      final snapshot = GameStateSnapshot.fromJson(json);
      expect(snapshot.sixteenCallStatus, 'passed');
      expect(snapshot.completedTricks, 5);
    });

    test('rejects a passed state before the bidding team reaches its bid', () {
      final json = validSave(
        status: 'passed',
        completed: 2,
        biddingTricks: 2,
        roundCompleted: 2,
        roundBiddingTricks: 2,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenLastTrickWinnerIndex'] = 2;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('accepts a consistent completed 16-call success', () {
      final json = validSave(
        status: 'succeeded',
        completed: 8,
        biddingTricks: 8,
        teamPoints: 16,
        opponentPoints: -16,
        roundCompleted: 8,
        roundBiddingTricks: 8,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenCallerIndex'] = 2
        ..['sixteenLastTrickWinnerIndex'] = 2;

      final snapshot = GameStateSnapshot.fromJson(json);
      expect(snapshot.sixteenCallStatus, 'succeeded');
      expect(snapshot.sixteenCompletedTricks, 8);
    });

    test('rejects a successful 16-call save with an opposing final trick winner', () {
      final json = validSave(
        status: 'succeeded',
        completed: 8,
        biddingTricks: 8,
        teamPoints: 16,
        opponentPoints: -16,
        roundCompleted: 8,
        roundBiddingTricks: 8,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenCallerIndex'] = 2
        ..['sixteenLastTrickWinnerIndex'] = 1;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects a successful 16-call save unless all eight tricks belong to the bidding team', () {
      final json = validSave(
        status: 'succeeded',
        completed: 8,
        biddingTricks: 7,
        teamPoints: 16,
        opponentPoints: -16,
        roundCompleted: 8,
        roundBiddingTricks: 7,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenCallerIndex'] = 2
        ..['sixteenLastTrickWinnerIndex'] = 2;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('accepts a failed 16-call save after the first remaining trick is lost', () {
      final json = validSave(
        status: 'failed',
        completed: 5,
        biddingTricks: 4,
        teamPoints: -16,
        opponentPoints: 16,
        roundCompleted: 5,
        roundBiddingTricks: 4,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenCallerIndex'] = 2
        ..['sixteenLastTrickWinnerIndex'] = 1;

      final snapshot = GameStateSnapshot.fromJson(json);
      expect(snapshot.sixteenCallStatus, 'failed');
      expect(snapshot.sixteenBiddingTeamPoints, -16);
      expect(snapshot.sixteenOpposingTeamPoints, 16);
    });

    test('rejects a failed 16-call save after more than one lost remaining trick', () {
      final json = validSave(
        status: 'failed',
        completed: 6,
        biddingTricks: 4,
        teamPoints: -16,
        opponentPoints: 16,
        roundCompleted: 6,
        roundBiddingTricks: 4,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenCallerIndex'] = 2
        ..['sixteenLastTrickWinnerIndex'] = 1;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects a failed 16-call save without a lost remaining trick', () {
      final json = validSave(
        status: 'failed',
        completed: 4,
        biddingTricks: 4,
        teamPoints: -16,
        opponentPoints: 16,
        roundCompleted: 4,
        roundBiddingTricks: 4,
      )
        ..['bidAmount'] = 4
        ..['biddingTeam'] = 0
        ..['sixteenCallerIndex'] = 2
        ..['sixteenLastTrickWinnerIndex'] = 1;

      expect(
        () => GameStateSnapshot.fromJson(json),
        throwsFormatException,
      );
    });
  });
}
