import 'package:flutter_test/flutter_test.dart';
import 'package:loris_card_game/game/engine/game_state_snapshot.dart';

Map<String, dynamic> validSave({
  String status = 'notCalled',
  int completed = 0,
  int biddingTricks = 0,
  int teamPoints = 0,
  int opponentPoints = 0,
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
      'sixteenCallStatus': status,
      'sixteenCompletedTricks': completed,
      'sixteenBiddingTeamTricks': biddingTricks,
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

    test('accepts a consistent completed 16-call success', () {
      final snapshot = GameStateSnapshot.fromJson(validSave(
        status: 'succeeded',
        completed: 8,
        biddingTricks: 8,
        teamPoints: 16,
        opponentPoints: -16,
      ));
      expect(snapshot.sixteenCallStatus, 'succeeded');
      expect(snapshot.sixteenCompletedTricks, 8);
    });
  });
}
