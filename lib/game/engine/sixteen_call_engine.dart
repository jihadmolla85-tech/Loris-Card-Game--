enum SixteenCallStatus {
  notCalled,
  inProgress,
  passed,
  succeeded,
  failed,
}

class SixteenCallEngine {
  SixteenCallEngine({
    required this.playerCount,
    required this.biddingTeam,
    required this.bidAmount,
  }) {
    if (playerCount != 4 && playerCount != 6) {
      throw ArgumentError('Player count must be 4 or 6.');
    }

    if (biddingTeam != 0 && biddingTeam != 1) {
      throw ArgumentError('Team must be 0 or 1.');
    }

    if (bidAmount < 4 || bidAmount > 7) {
      throw ArgumentError(
        '16 Call is allowed only after bids 4 to 7.',
      );
    }
  }

  final int playerCount;
  final int biddingTeam;
  final int bidAmount;

  int completedTricks = 0;
  int biddingTeamTricks = 0;
  int? lastTrickWinnerIndex;
  int? callerIndex;

  SixteenCallStatus status = SixteenCallStatus.notCalled;

  int biddingTeamPoints = 0;
  int opposingTeamPoints = 0;

  bool get isRoundEnded =>
      completedTricks == 8 ||
      status == SixteenCallStatus.failed ||
      status == SixteenCallStatus.succeeded;

  bool get canCall =>
      status == SixteenCallStatus.notCalled &&
      completedTricks > 0 &&
      completedTricks < 8 &&
      biddingTeamTricks == bidAmount &&
      completedTricks == biddingTeamTricks &&
      lastTrickWinnerIndex != null &&
      (lastTrickWinnerIndex! % 2) == biddingTeam;

  void call16({required int callerPlayerIndex}) {
    if (status != SixteenCallStatus.notCalled) {
      throw StateError('16 Call has already been made.');
    }

    if (completedTricks == 0 || completedTricks >= 8) {
      throw StateError(
        '16 Call is not allowed at this time.',
      );
    }

    if (biddingTeamTricks != bidAmount ||
        completedTricks != biddingTeamTricks) {
      throw StateError(
        'Bidding team must reach its bid without losing a trick.',
      );
    }

    if (callerPlayerIndex < 0 ||
        callerPlayerIndex >= playerCount) {
      throw ArgumentError('Invalid caller index.');
    }

    if (callerPlayerIndex != lastTrickWinnerIndex) {
      throw StateError(
        'Only the previous trick winner can call 16.',
      );
    }

    if (callerPlayerIndex % 2 != biddingTeam) {
      throw StateError(
        'Only a member of the bidding team can call 16.',
      );
    }

    callerIndex = callerPlayerIndex;
    status = SixteenCallStatus.inProgress;
  }

  /// Closes the one-time 16-call opportunity without ending the round.
  ///
  /// Only the player who won the trick that completed the bid may pass.
  void pass16({required int passerPlayerIndex}) {
    if (!canCall) {
      throw StateError('16 Call is not available to pass.');
    }

    if (passerPlayerIndex < 0 || passerPlayerIndex >= playerCount) {
      throw ArgumentError('Invalid passer index.');
    }

    if (passerPlayerIndex != lastTrickWinnerIndex) {
      throw StateError('Only the previous trick winner can pass 16.');
    }

    if (passerPlayerIndex % 2 != biddingTeam) {
      throw StateError('Only a member of the bidding team can pass 16.');
    }

    status = SixteenCallStatus.passed;
  }

  SixteenCallStatus recordTrickWinner(int winnerIndex) {
    if (isRoundEnded) {
      throw StateError('The round has already ended.');
    }

    if (canCall) {
      throw StateError(
        'Resolve the 16-call decision before starting the next trick.',
      );
    }

    if (winnerIndex < 0 || winnerIndex >= playerCount) {
      throw ArgumentError('Invalid winner index.');
    }

    completedTricks++;
    lastTrickWinnerIndex = winnerIndex;

    final winnerTeam = winnerIndex % 2;

    if (winnerTeam == biddingTeam) {
      biddingTeamTricks++;
    }

    if (status == SixteenCallStatus.inProgress) {
      if (winnerTeam != biddingTeam) {
        status = SixteenCallStatus.failed;
        biddingTeamPoints = -16;
        opposingTeamPoints = 16;
      } else if (completedTricks == 8) {
        status = SixteenCallStatus.succeeded;
        biddingTeamPoints = 16;
        opposingTeamPoints = -16;
      }
    }

    return status;
  }
}
