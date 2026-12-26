import 'package:flutter_test/flutter_test.dart';
import 'package:loris_card_game/game/engine/game_state_snapshot.dart';

void main() {
  group('GameStateSnapshot versioning', () {
    test('loads version 1 snapshots', () {
      final snapshot = GameStateSnapshot.fromJson({
        'version': 1,
        'dealerIndex': 0,
        'dealerAdvanced': false,
        'teamAScore': 0,
        'teamBScore': 0,
      });

      expect(snapshot.version, 1);
      expect(snapshot.dealerIndex, 0);
      expect(snapshot.hasSixteenCallState, isFalse);
    });

    test('round-trips the one-time 16-call decision through JSON', () {
      const snapshot = GameStateSnapshot(
        dealerIndex: 1,
        dealerAdvanced: false,
        teamAScore: 0,
        teamBScore: 0,
        playerCount: 6,
        biddingTeam: 1,
        bidAmount: 4,
        completedTricks: 4,
        biddingTeamTricks: 4,
        sixteenCallStatus: 'passed',
        sixteenCompletedTricks: 4,
        sixteenBiddingTeamTricks: 4,
        sixteenLastTrickWinnerIndex: 3,
      );

      final restored = GameStateSnapshot.fromJson(snapshot.toJson());

      expect(restored.sixteenCallStatus, 'passed');
      expect(restored.sixteenCompletedTricks, 4);
      expect(restored.sixteenBiddingTeamTricks, 4);
      expect(restored.sixteenLastTrickWinnerIndex, 3);
      expect(restored.sixteenCallerIndex, isNull);
      expect(restored.hasSixteenCallState, isTrue);
    });

    test('rejects unsupported player counts in saved matches', () {
      expect(
        () => GameStateSnapshot.fromJson({
          'version': 1,
          'dealerIndex': 0,
          'dealerAdvanced': false,
          'teamAScore': 0,
          'teamBScore': 0,
          'playerCount': 5,
        }),
        throwsFormatException,
      );
    });

    test('rejects hand arrays that do not match the saved player count', () {
      expect(
        () => GameStateSnapshot.fromJson({
          'version': 1,
          'dealerIndex': 0,
          'dealerAdvanced': false,
          'teamAScore': 0,
          'teamBScore': 0,
          'playerCount': 4,
          'hands': [[], [], []],
        }),
        throwsFormatException,
      );
    });

    test('rejects impossible trick counters and out-of-range player indices', () {
      final base = {
        'version': 1,
        'dealerIndex': 0,
        'dealerAdvanced': false,
        'teamAScore': 0,
        'teamBScore': 0,
        'playerCount': 4,
      };
      expect(
        () => GameStateSnapshot.fromJson({
          ...base,
          'completedTricks': 2,
          'biddingTeamTricks': 3,
        }),
        throwsFormatException,
      );
      expect(
        () => GameStateSnapshot.fromJson({
          ...base,
          'firstPlayerIndex': 4,
        }),
        throwsFormatException,
      );
    });

    test('rejects malformed trick metadata with a format error', () {
      final base = {
        'version': 1,
        'dealerIndex': 0,
        'dealerAdvanced': false,
        'teamAScore': 0,
        'teamBScore': 0,
        'playerCount': 4,
      };

      expect(
        () => GameStateSnapshot.fromJson({
          ...base,
          'trickPlays': ['not-a-play'],
        }),
        throwsFormatException,
      );
      expect(
        () => GameStateSnapshot.fromJson({
          ...base,
          'trickPlays': [
            {'playerIndex': 'one', 'card': {}},
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => GameStateSnapshot.fromJson({
          ...base,
          'trickPlays': [
            {'playerIndex': 1, 'card': 'not-a-card'},
          ],
        }),
        throwsFormatException,
      );
    });

    test('rejects invalid bidding and 16-call metadata', () {
      final base = {
        'version': 1,
        'dealerIndex': 0,
        'dealerAdvanced': false,
        'teamAScore': 0,
        'teamBScore': 0,
      };

      expect(
        () => GameStateSnapshot.fromJson({...base, 'biddingTeam': 2}),
        throwsFormatException,
      );
      expect(
        () => GameStateSnapshot.fromJson({...base, 'bidAmount': 9}),
        throwsFormatException,
      );
      expect(
        () => GameStateSnapshot.fromJson({
          ...base,
          'sixteenCallStatus': 'maybe',
        }),
        throwsFormatException,
      );
    });

    test('rejects snapshots from unsupported future versions', () {
      expect(
        () => GameStateSnapshot.fromJson({
          'version': 2,
          'dealerIndex': 0,
          'dealerAdvanced': false,
          'teamAScore': 0,
          'teamBScore': 0,
        }),
        throwsFormatException,
      );
    });
  });
}
