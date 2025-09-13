// SPDX-License-Identifier: None

pragma solidity ^0.8.18;

import "exam-2024-07-01-specs.sol";

//block.prevrandao used here, has a problem in remix vm: it returns always 0,
//so the first player always win (but script forces u tu use it)

contract LotteryToken is ERC20, LotteryTokenSpecs {

    uint256 public override totalSupply;
    mapping(address => uint256) public override balanceOf;
    mapping(address => mapping(address => uint256))public override allowance;
    address[] usersId;
    uint costTicket;
    uint duration;
    uint creationTime;
    bool closed;
    address lotteryWinner;
    uint _amountWon;

    modifier validId(address id){
        require(id != address(0), "insert a valid address");
        _;
    }

    modifier validAmount(uint amount){
        require(amount > 0, "insert an amount > 0");
        _;
    }

    modifier differentAddresses(address firstAddress, address secondAddress){
        require(firstAddress != secondAddress, "operation not allowed for same addresses");
        _;
    }

    modifier lotteryOnGoing{
        if(block.timestamp > creationTime + duration)
            revert LotteryAlreadyExpired();
        _;
    }

    modifier enoughAmount(address id, uint amount){
        require(balanceOf[id] >= amount, "sender doesn't have enough amount");
        _;
    }

    constructor(uint durationInSecs, uint costPerTicket){
        require(durationInSecs > 0, "insert a duration > 0");
        require(costPerTicket > 0, "insert a cost per ticket > 0");
        creationTime = block.timestamp;
        duration = durationInSecs;
        costTicket = costPerTicket;
    }

    function transfer(address recipient, uint256 amount) lotteryOnGoing validId(recipient)
            differentAddresses(msg.sender, recipient) validAmount(amount)
            enoughAmount(msg.sender, amount) override external returns (bool){

        balanceOf[msg.sender]-= amount;
        balanceOf[recipient]+= amount;
        if(!userInList(recipient))
            usersId.push(recipient);
        emit Transfer(msg.sender, recipient, amount);
        return true;
    }

    function approve(address delegate, uint256 amount) validId(delegate) 
            validAmount(amount) enoughAmount(msg.sender, amount) differentAddresses(msg.sender, delegate)
            lotteryOnGoing override external returns (bool){
        
        allowance[msg.sender][delegate] = amount;
        emit Approval(msg.sender, delegate, amount);
        return true;
    }

    function transferFrom(address sender, address recipient, uint256 amount) lotteryOnGoing
            validId(sender) validId(recipient) validAmount(amount) enoughAmount(sender, amount)
            differentAddresses(msg.sender, sender) 
            differentAddresses(sender, recipient) override external returns (bool){
        
        require(allowance[sender][msg.sender] >= amount, "u re not allowed to spend this amount");
        balanceOf[sender]-= amount;
        balanceOf[recipient]+= amount;
        allowance[sender][msg.sender]-= amount;
        if(!userInList(recipient))
            usersId.push(recipient);
        emit Transfer(sender, recipient, amount);
        return true;
    }

    function buyTickets() lotteryOnGoing external payable override{

        if(msg.value < costTicket)
            revert NotEnoughFundsForATicket(costTicket);
        uint nTicket = msg.value / costTicket;
        balanceOf[msg.sender]+= nTicket;
        totalSupply+= nTicket;
        if(!userInList(msg.sender))
            usersId.push(msg.sender);
    }

    function checkoutLottery() external override returns (address winner){

        if(block.timestamp <= creationTime + duration)
            revert LotteryNotYetExpired(creationTime + duration - block.timestamp);
        require(!closed, "lottery already closed");
        if(totalSupply == 0){
            emit LotteryClosedWithoutTickets();
            closed = true;
            return address(0);
        }
        winner = findWinner();
        uint amountWon = address(this).balance;
        payable(winner).transfer(amountWon);
        closed = true;
        lotteryWinner = winner;
        _amountWon = amountWon;
        emit LotteryClosedWithWinner(winner, amountWon);
    }

    function getCostPerTicket() external view override  returns (uint cost){
        cost = costTicket;
    }

    function getWinner() external view override returns (address winner, uint amount){
        require(closed, "lottery isn't still closed");
        winner = lotteryWinner;
        amount = _amountWon;
    }

    function getRemainingTimeInSecs() lotteryOnGoing external view override returns (uint){
        return (creationTime + duration - block.timestamp);
    }

    function userInList(address id) internal view returns(bool){
        for(uint i = 0; i < usersId.length; i++)
            if(usersId[i] == id)
                return true;
        return false;
    } 

    function findWinner() internal view returns (address){
        uint winnerTicket = (block.prevrandao % totalSupply) + 1;
        uint progressiveTicket = 0;
        for(uint i = 0; i < usersId.length; i++){
            address user = usersId[i];
            for(uint j = 0; j < balanceOf[user]; j++){
                if(winnerTicket == ++progressiveTicket)
                    return user;
            }
        }
        return address(0);
    }

}