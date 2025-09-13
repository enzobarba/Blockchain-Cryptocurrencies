// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2023-06-30-specs.sol";

contract BingoGame is BingoGameSpecs {

    uint immutable _cardCost;
    uint immutable _bookingPeriodInHours;
    uint immutable creationTime;
    bool gameEnded;
    mapping(address => Card[]) playerCards;
    uint nPlayers;
    Card[] allCards;
    mapping(uint => address) ownerOf; 
    mapping(uint => bool) isExtracted;
    address[] fiveInARowWinners;
    address[] bingoWinners;

    modifier gameNotEnded{
        if(gameEnded)
            revert GameAlreadyEnded();
        _;
    }

    modifier isExtractionPhase{
        if(block.timestamp <= creationTime + (_bookingPeriodInHours)){
        //if(block.timestamp <= creationTime + (_bookingPeriodInHours * 1 hours)){
            uint secondsToGo = creationTime + (_bookingPeriodInHours * 1 hours) - block.timestamp;
            revert ExtractionPhaseNotYetStarted(secondsToGo);
        }
        _;
    }

    constructor(uint bookingPeriodInHours, uint cardCost){
        require(bookingPeriodInHours > 0, "insert a booking period greater than 0");
        require(cardCost > 0, "insert a card cost greater than 0");
        _cardCost = cardCost;
        _bookingPeriodInHours = bookingPeriodInHours;
        creationTime = block.timestamp;
        gameEnded = false;
    }

    
    function buyCards() payable external gameNotEnded override {
        if(block.timestamp > creationTime + (_bookingPeriodInHours))
        //if(block.timestamp > creationTime + (_bookingPeriodInHours* 1 hours))
            revert BookingPeriodAlreadyExpired();
        if(msg.value < _cardCost)
            revert InsufficientFundsToBuyEvenACard(msg.value, _cardCost);
        if(playerCards[msg.sender].length == 0)
            nPlayers++;
        uint nCards = msg.value / _cardCost;
        for(uint i = 0; i < nCards; i++){
            Card memory c = createCard(i);
            uint idCard = allCards.length;
            ownerOf[idCard] = msg.sender;
            allCards.push(c);
            playerCards[msg.sender].push(c);
        }
        emit PurchaseOfCards(msg.sender, nCards);
    }

    function extractNextNumber() gameNotEnded isExtractionPhase external override returns (uint8 number){
        uint attempts;
        do{
            number = uint8(uint256(keccak256(abi.encode(block.timestamp, block.difficulty, attempts++))) % 75 + 1);
        }while(isExtracted[number]);
        isExtracted[number] = true;
        uint[] memory idCardsMatched = getCardsMatched(number);
        emit NumberExtraction(number, idCardsMatched.length);
        if(fiveInARowWinners.length == 0){
            for(uint i = 0; i < idCardsMatched.length; i++){
                uint idCard = idCardsMatched[i];
                if(checkFiveInARowWinners(allCards[idCard]))
                    fiveInARowWinners.push(ownerOf[idCard]);   
            }
            if(fiveInARowWinners.length > 0)
                closeCheckFiveInARow();
        }
        else{
            for(uint i = 0; i < idCardsMatched.length; i++){
                uint idCard = idCardsMatched[i];
                if(checkBingoWinners(allCards[idCard]))
                    bingoWinners.push(ownerOf[idCard]);   
            }
            if(bingoWinners.length > 0)
                closeBingo();
        }
    }

    function isItExtracted(uint8 number) isExtractionPhase external view override returns (bool){
        require(number >= 1  && number <= 75, "number not valid");
        return isExtracted[number];
    }

    function getMyCards() external view override returns (Card[] memory cards){
        if(playerCards[msg.sender].length == 0)
            revert EnquirerIsNotAGamer();
        cards = playerCards[msg.sender];
    }

    function getNumberOfPlayers() external view override returns (uint players){
        players = nPlayers;
    }

    function getNumberOfCards() external view override returns (uint cards){
        cards = allCards.length;
    }

    function getCardCost() external view override returns (uint cost){
        cost = _cardCost;
    }

    function getGameState() external view override returns (GameState state){
        if(gameEnded == true)
            state = GameState.Ended;
        else if(block.timestamp > creationTime + (_bookingPeriodInHours * 1 hours))
            state = GameState.Extraction;
        else 
            state = GameState.Booking;
    }

    function createCard(uint nCard) internal view returns (Card memory){
        uint8[75] memory allNumbers;
        for(uint8 i = 0; i < 75; i++)
            allNumbers[i] = i+1;
        for(uint8 i = 0; i < 75; i++){
            uint8 exchange = uint8(uint256(keccak256(abi.encode(block.timestamp, block.difficulty, i, nCard))) % 75);
            uint8 tmp = allNumbers[i];
            allNumbers[i] = allNumbers[exchange];
            allNumbers[exchange] = tmp;
        }
        uint8 [5][3] memory cardCells;
        uint8 counter;
        for(uint i = 0; i < 3; i++)
            for(uint j = 0; j < 5; j++)
                cardCells[i][j] = allNumbers[counter++];
        Card memory c = Card({cells: cardCells});
        return c;
    }

    function getCardsMatched(uint8 number) internal view returns(uint[] memory idCardsMatched){
        uint cardMatched = 0;
        for(uint i = 0; i < allCards.length; i++){
            Card storage c = allCards[i];
            for(uint j = 0; j < 3; j++)
                for(uint k = 0; k < 5; k++)
                    if(c.cells[j][k] == number)
                        cardMatched++;
        }
        idCardsMatched = new uint[](cardMatched); 
        uint z = 0;
        for(uint i = 0; i < allCards.length; i++){
            Card storage c = allCards[i];
            for(uint j = 0; j < 3; j++)
                for(uint k = 0; k < 5; k++)
                    if(c.cells[j][k] == number)
                        idCardsMatched[z++] = i;
        }
    }

    function checkFiveInARowWinners(Card memory c) internal view returns(bool){
        for(uint j = 0; j < 3; j++){
            uint extractedInARow = 0;
            for(uint k = 0; k < 5; k++){
                if(isExtracted[c.cells[j][k]])
                    extractedInARow++;
            }
            if(extractedInARow == 5)
                return true;
        }
        return false;
    }

     function checkBingoWinners(Card memory c) internal view returns(bool){
        for(uint j = 0; j < 3; j++){
            for(uint k = 0; k < 5; k++){
                if(!isExtracted[c.cells[j][k]])
                    return false;
            }
        }
        return true;
    }

    function closeCheckFiveInARow() internal {
        uint amountWon = address(this).balance * 30 / 100;
        emit FiveInARowHasBeenWon(amountWon, fiveInARowWinners.length);
        for(uint i = 0; i < fiveInARowWinners.length; i++)
            emit PrizePayed(amountWon / fiveInARowWinners.length, fiveInARowWinners[i]);
    }

    function closeBingo() internal {
        uint amountWon = address(this).balance;
        emit BingoHasBeenWon(amountWon, bingoWinners.length);
        for(uint i = 0; i < bingoWinners.length; i++)
            emit PrizePayed(amountWon / bingoWinners.length, bingoWinners[i]);
        gameEnded = true;
    }
    
}