// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2021-06-22-specs.sol";

contract TrustworthyRockPaperScissorsTournament is TrustworthyRockPaperScissorsTournamentSpecs{

    enum MoveType{
        Scissor,
        Paper,
        Rock
    }

    enum GamePhase{
        Ongoing,
        Ended
    }

    struct PlayerInfo{
        address playerAddress;
        uint8 nWins;
        MoveType[] moves;
    }

    uint8 public override disputedMatches;
    address immutable creator;
    uint8 immutable _targetWins;
    uint256 immutable _singleMatchFee;
    mapping(Player => PlayerInfo) players;
    GamePhase gamePhase;

    constructor(address payable firstPlayer, address payable secondPlayer, uint8 targetWins, uint256 singleMatchFee){
        require(firstPlayer != address(0), "insert valid address of first player");
        require(secondPlayer != address(0), "insert valid address of second player");
        require(firstPlayer != secondPlayer, "insert different addresses");
        require(targetWins > 0, "insert a target wins greater than zero");
        _targetWins = targetWins;
        creator = msg.sender;
        _singleMatchFee = singleMatchFee;
        gamePhase = GamePhase.Ongoing; 
        players[Player.First] = PlayerInfo({playerAddress: firstPlayer, nWins: 0, moves: new MoveType[](0)});
        players[Player.Second] = PlayerInfo({playerAddress: secondPlayer, nWins: 0, moves: new MoveType[](0)});
    } 

   function moveRock() external payable override{
        genericMove(MoveType.Rock);
   }

    function movePaper() external payable override{
        genericMove(MoveType.Paper);
    }

    function moveScissor() external payable override {
        genericMove(MoveType.Scissor);
    }

    function genericMove(MoveType move) internal {
        require(msg.sender == players[Player.First].playerAddress ||
                msg.sender == players[Player.Second].playerAddress, "u're not a player");
        require(gamePhase == GamePhase.Ongoing, "match is ended");
        require(msg.value >= _singleMatchFee, "insert enough fee");
        Player playerOrder = (players[Player.First].playerAddress == msg.sender ? Player.First : Player.Second);
        Player advOrder = (playerOrder == Player.First ? Player.Second : Player.First);
        PlayerInfo storage playerMoved = players[playerOrder];
        PlayerInfo storage playerAdv = players[advOrder];
        require(playerMoved.moves.length <= playerAdv.moves.length + 1, "wait another adv move");
        playerMoved.moves.push(move);
        if(playerMoved.moves.length <= playerAdv.moves.length){
            MoveType firstMove = move;
            MoveType secondMove = playerAdv.moves[playerMoved.moves.length - 1];
            uint winnerIndex = checkWinnerMatch(firstMove, secondMove);
            disputedMatches++;
            if(winnerIndex != 0){
                Player winnerOrder = (winnerIndex == 1 ? playerOrder : advOrder);
                players[winnerOrder].nWins++;
                emit MatchWonBy(winnerOrder, disputedMatches);
                checkWinnerTournament(winnerOrder);
            }
        }
    }

    function checkWinnerMatch(MoveType firstMove, MoveType secondMove) internal pure returns (uint){
        if(firstMove == secondMove)
            return 0;
        else if((firstMove == MoveType.Paper && secondMove == MoveType.Rock) ||
                (firstMove == MoveType.Rock && secondMove == MoveType.Scissor) ||
                (firstMove == MoveType.Scissor && secondMove == MoveType.Paper)
        )
            return 1;
        else 
            return 2;
    }

    function checkWinnerTournament(Player playerOrder) internal {
        if(players[playerOrder].nWins == _targetWins){
            gamePhase = GamePhase.Ended;
            address winner = players[playerOrder].playerAddress;
            if (address(this).balance > 0) 
                payable(winner).transfer(address(this).balance);
            emit TournamentWonBy(playerOrder);
            selfdestruct(payable(creator));
        }
    }
}
