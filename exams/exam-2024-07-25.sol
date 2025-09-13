// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2024-07-25-specs.sol";

contract DMICards is DMICardsSpecs, SimplifiedERC721 {

    enum ChallengePhase{
        Launched,
        Withdrawn,
        Completed
    }

    struct Player{
        uint hoursCooldownCreation;
        uint hoursCooldownLaunchChallenge;
    }   
    
    struct Card{
        uint attackScore;
        uint defenseScore;
    }

    struct Challenge{
        address attacker;
        address defender;
        uint attackerCard;
        uint betValue;
        ChallengePhase phase;
    }

    uint256 public immutable override baseFee;
    uint256 public immutable override hoursBetweenOps;
    address immutable manager;
    uint256 public override totalSupply;
    mapping(address => uint256) public override balanceOf;
    mapping(uint256 => address) public override ownerOf;
    mapping(address => Player) players;
    mapping(uint256 => Card) cards;
    Challenge[] challenges;
    uint totalBets;


    modifier validAddress(address id){
        require(id != address(0), "insert a valid address");
        _;
    }

    modifier differentAddresses(address firstAddress, address secondAddress){
        require(firstAddress != secondAddress, "insert two different addresses");
        _;
    }

    modifier validCard(uint id){
        require(id < totalSupply, "card does not exist");
        _;
    }

    modifier cardOwned(uint id){
        if(ownerOf[id] != msg.sender)
            revert CardNotOwned(id);
        _;
    }

    constructor(uint256 _baseFee, uint256 _hoursBetweenOps){
        require(_baseFee > 0, "base fee has to be > 0");
        require(_hoursBetweenOps > 0, "hours between ops has to be > 0");
        baseFee = _baseFee;
        hoursBetweenOps = _hoursBetweenOps;
        manager = msg.sender;
    }

    function createCard() external payable override returns (uint256 id){

        if(players[msg.sender].hoursCooldownCreation != 0 && block.timestamp < (players[msg.sender].hoursCooldownCreation * 60 * 60))
            revert TooEarlyOperation(players[msg.sender].hoursCooldownCreation - (block.timestamp / 60 / 60));
        require(msg.value == baseFee * 100, "fee has to be base fee * 100");
        id = totalSupply;
        balanceOf[msg.sender]++;
        totalSupply++;
        ownerOf[id] = msg.sender;
        players[msg.sender].hoursCooldownCreation = (block.timestamp + (hoursBetweenOps*3600)) / 3600;
        uint attack = uint256(keccak256(abi.encode(block.timestamp, block.prevrandao, 1))) % 41 + 10;
        uint defense = uint256(keccak256(abi.encode(block.timestamp, block.prevrandao, 2))) % 41 + 10;
        cards[id] = Card({attackScore: attack, defenseScore: defense});
        emit CardGenerated(msg.sender, id, attack, defense);
    }

    function launchChallenge(address challenged, uint256 cardId) validAddress(challenged)
            differentAddresses(msg.sender, challenged) validCard(cardId) cardOwned(cardId)  external payable override{

        if(players[msg.sender].hoursCooldownLaunchChallenge != 0 && block.timestamp < (players[msg.sender].hoursCooldownLaunchChallenge * 60 * 60))
            revert TooEarlyOperation(players[msg.sender].hoursCooldownLaunchChallenge - (block.timestamp / 60 / 60));
        if(msg.value <= 100 * baseFee)
            revert InsufficientFee(100*baseFee + 1);
        require(balanceOf[challenged] > 0, "adv has no cards");
        if(findChallenge(msg.sender, challenged) != -1)
            revert ChallengeAlreadyExists(msg.sender, challenged);
        uint bet = msg.value - (100 * baseFee);
        challenges.push(Challenge({attacker: msg.sender, defender: challenged, attackerCard: cardId,
                        betValue: bet, phase: ChallengePhase.Launched}));
        players[msg.sender].hoursCooldownLaunchChallenge = (block.timestamp + (hoursBetweenOps*3600)) / 3600;
        totalBets+= bet;
        emit ChallengeLaunched(msg.sender, cardId, challenged, bet);
    }


    function withdrawChallenge(address challenged) validAddress(challenged)
            differentAddresses(msg.sender, challenged) external override{

        int indexChallenge = findChallenge(msg.sender, challenged);
        if(indexChallenge == -1)
            revert ChallengeDoesNotExist(msg.sender, challenged);
        Challenge storage c = challenges[uint(indexChallenge)];
        c.phase = ChallengePhase.Withdrawn;
        uint bet = c.betValue;
        payable(msg.sender).transfer(bet);
        totalBets-= bet;
        emit ChallengeWithDrawn(msg.sender, challenged);
    }

    function takeUpChallenge(address challenger, uint256 cardId) validAddress(challenger)
            differentAddresses(msg.sender, challenger) validCard(cardId) cardOwned(cardId) external payable override{
        
        int indexChallenge = findChallenge(challenger, msg.sender);
        if(indexChallenge == -1)
            revert ChallengeDoesNotExist(challenger, msg.sender);
        Challenge storage c = challenges[uint(indexChallenge)];
        if(msg.value < (baseFee * 100 + c.betValue))
            revert InsufficientFee(baseFee * 100 + c.betValue);
        emit ChallengeTakenUp(challenger, msg.sender, cardId);
        completeChallenge(uint(indexChallenge), cardId);
    }

    function withdrawFees(uint256 amount) external override{
        require(msg.sender == manager, "you have to be the manager");
        if(amount > (address(this).balance - totalBets))
            revert InsufficientFee(address(this).balance - totalBets);
        payable(manager).transfer(amount);
    }
    
    function transfer(address _to, uint256 _tokenId) validAddress(_to)
            differentAddresses(msg.sender, _to) validCard(_tokenId) cardOwned(_tokenId) external override {
        
        balanceOf[msg.sender]--;
        balanceOf[_to]++;
        ownerOf[_tokenId] = _to;
        emit Transfer(msg.sender, _to, _tokenId);
    }

    function findChallenge(address firstAddress, address secondAddress) internal view returns(int){
        for(uint i = 0; i < challenges.length; i++){
            Challenge storage c = challenges[i];
            if(c.phase == ChallengePhase.Launched)
                if(c.attacker == firstAddress && c.defender == secondAddress)  
                    return int(i);
        }
        return -1;
    }

    function completeChallenge(uint i, uint defenderCard) internal{
        Challenge storage c = challenges[i];
        Card storage attackCard = cards[c.attackerCard];
        Card storage defendeCard = cards[defenderCard];
        uint A1 = attackCard.attackScore;
        uint D1 = attackCard.defenseScore;
        uint A2 = defendeCard.attackScore;
        uint D2 = defendeCard.defenseScore;
        uint R = uint256(keccak256(abi.encode(block.timestamp, block.prevrandao))) % 61;
        int X = int(A1) - int(D2) - (int(A2) - int(D1));
        X = (R <= 30 ? X - int(R) : X + int(R));
        address winner = (X >= 0 ? c.attacker : c.defender);
        Card storage winnerCard = (winner == c.attacker ? attackCard : defendeCard);
        Card storage loserCard = (winner == c.attacker ? defendeCard : attackCard);
        winnerCard.attackScore+= (winnerCard.attackScore * 10 / 100);
        winnerCard.defenseScore+= (winnerCard.defenseScore * 10 / 100);
        loserCard.attackScore-= (loserCard.attackScore * 10 / 100);
        loserCard.defenseScore-= (loserCard.defenseScore * 10 / 100);
        payable(winner).transfer(2*c.betValue);
        totalBets-= (2*c.betValue);
        c.phase = ChallengePhase.Completed;
        emit ChallengeCompleted(winner);
    }

}