// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2022-06-24-specs.sol";

contract MafiaToken is ERC20, MafiosoTokenSpecs{

    struct Picciotto{
        uint nChildren;
        bool registered;
    }

    uint256 public override totalSupply;
    mapping (address => uint256) public override balanceOf;
    mapping (address => mapping(address => uint256)) public override allowance;
    address public immutable override godfather;
    address[] picciottiList; 
    mapping (address => Picciotto) picciottiMap;
    uint8 public override pizzoRate;
    uint public override picciottiSalary;
    uint lastPaymentTime;

    modifier onlyGodfather{
        require(msg.sender == godfather, "you re not the godfather");
        _;
    }

    modifier validAddress(address addr){
        require(addr != address(0), "insert a valid address");
        _;
    }

    modifier notGodfather(address addr){
        require(addr != godfather, "insert a valid different from godfather");
        _;
    }

    modifier positiveAmount(uint256 amount){
        require(amount > 0, "insert a positive amount");
        _;
    }

    modifier picciottoOrGodfather(address addr){
        require(picciottiMap[addr].registered || addr == godfather, "address not recognized");
        _;
    }

    modifier differentAddresses(address firstAddress, address secondAddress){
        require(firstAddress != secondAddress, "enter different addresses");
        _;
    }

    constructor(uint initialSupply){
        require(initialSupply > 0, "insert a inital value of token greater than 0");
        totalSupply = initialSupply;
        godfather = msg.sender;
        balanceOf[godfather] = initialSupply;
        lastPaymentTime = block.timestamp;
        picciottiSalary = 100;
    }


    function transfer(address recipient, uint256 amount) validAddress(recipient) positiveAmount(amount) 
            picciottoOrGodfather(msg.sender) picciottoOrGodfather(recipient) differentAddresses(msg.sender, recipient)
            external override returns (bool){

        require(balanceOf[msg.sender] >= amount, "not enough tokens");
        moveAmount(msg.sender, recipient, amount);
        return true;

    }

    function approve(address delegate, uint256 amount) positiveAmount(amount) differentAddresses(msg.sender, delegate)
            picciottoOrGodfather(msg.sender) picciottoOrGodfather(delegate) external override returns (bool){

        require(amount <= balanceOf[msg.sender], "can't allow more than u have");
        allowance[msg.sender][delegate] = amount;
        emit Approval(msg.sender, delegate, amount);
        return true;

    }

    function transferFrom(address sender, address recipient, uint256 amount) positiveAmount(amount) 
            picciottoOrGodfather(msg.sender) picciottoOrGodfather(sender) picciottoOrGodfather(recipient)
            external override returns (bool){
            
            require(msg.sender != sender && msg.sender != recipient && sender != recipient, "insert all different addresses");
            require(allowance[sender][msg.sender] >= amount, "you're not allowed to transfer these tokens");
            require(balanceOf[sender] >= amount, "sender hasn't enough tokens");
            allowance[sender][msg.sender] -= amount;
            moveAmount(sender, recipient, amount);            
            return true;

    }

    function addPicciotto(address id, uint8 children) notGodfather(id) validAddress(id) onlyGodfather external override{

        require(picciottiMap[id].registered == false, "picciotto already exists");
        picciottiList.push(id);
        picciottiMap[id] = Picciotto({registered: true, nChildren: children});

    }

    function removePicciotto(address id) notGodfather(id) validAddress(id) onlyGodfather external override{

        require(picciottiMap[id].registered == true, "picciotto doesn't exist");
        picciottiMap[id].registered = false;
        picciottiMap[id].nChildren = 0;
        totalSupply-= balanceOf[id];
        balanceOf[id] = 0;
        for (uint i = 0; i < picciottiList.length; i++) {
            address other = picciottiList[i];
            allowance[id][other] = 0;
            allowance[other][id] = 0;  
        }
        allowance[id][godfather] = 0;
        allowance[godfather][id] = 0;
        uint indexPicciotto;
        for(uint i = 0; i < picciottiList.length; i++){
            if(picciottiList[i] == id)
                indexPicciotto = i;
        }
        picciottiList[indexPicciotto] = picciottiList[picciottiList.length - 1];
        picciottiList.pop();
        delete picciottiMap[id];
    }

    function picciotti() external view override returns (address[] memory){
        return picciottiList;
    }

    function forgeNewTokens(uint additionalSupply) external onlyGodfather positiveAmount(additionalSupply) override{

        balanceOf[godfather]+= additionalSupply;
        totalSupply+= additionalSupply;

    }

    //in realtà, da consegna non dovrebbe esserci pizzo, ma in soluzione il prof lo fa
    function stealTokens(address robbed, uint amount) positiveAmount(amount) differentAddresses(msg.sender, robbed) 
            picciottoOrGodfather(msg.sender) external{

        require(picciottiMap[robbed].registered, "can't steal to an unrecognized account");
        require(balanceOf[robbed] >= amount, "account to steal hasn't enough tokens");
        moveAmount(robbed, msg.sender, amount);
        
    }

    function setPizzoRate(uint8 rate) external onlyGodfather override{
        require(rate <= 100, "insert a value between 0 and 100");
        pizzoRate = rate;
    }

    function setPicciottiPerChildSalary(uint amount) external onlyGodfather positiveAmount(amount) override{
        picciottiSalary = amount;
    }

    //in realtà, da consegna non dovrebbe esserci pizzo, ma in soluzione il prof lo fa
    function triggerMonthlyPicciottiSalary() external override{

        require(block.timestamp >= (lastPaymentTime + (30)), "can't trigger, it's not yet time");
        //require(block.timestamp >= (lastPaymentTime + (30*24*60*60)), "can't trigger, it's not yet time");
        uint months = (block.timestamp - lastPaymentTime) / (30*24*60*60);
        lastPaymentTime+= months * 30*24*60*60;
        for(uint i = 0; i < picciottiList.length; i++){
            Picciotto storage p = picciottiMap[picciottiList[i]];
            uint salary = (p.nChildren + 1) * picciottiSalary * months;
            moveAmount(godfather, picciottiList[i], salary);
        }

    }

    function moveAmount(address from, address to, uint amount) internal{
        uint pizzo = amount*pizzoRate/100;
        balanceOf[from]-= amount;
        balanceOf[to]+= (amount - pizzo);
        balanceOf[godfather]+= pizzo;
        emit Transfer(from, to, amount - pizzo);
        if(pizzo > 0)
            emit Transfer(from, godfather, pizzo);
    }

}