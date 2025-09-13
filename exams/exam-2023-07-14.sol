// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2023-07-14-specs.sol";

contract CryptoPigeon is CryptoPigeonSpecs, SimplifiedERC721{

    uint256 public override birthFee;
    uint256 public override renamingFee;
    uint256 public override totalSupply;
    mapping(address => uint256) public override balanceOf;
    mapping(uint256 => address) public override ownerOf;
    address immutable manager;
    uint256 immutable pubertyBlockPeriodInSecs;
    uint256 immutable cooldownBlockPeriodInSecs;
    Pigeon[] pigeons;

    modifier validId(uint256 id){
        if(id >= pigeons.length)
            revert PigeonIdentifierUnknown();
        _;
    }

    modifier onlyManager{
        if(msg.sender != manager)
            revert ManagerReservedAction();
        _;
    }

    modifier enoughAmount(uint amountSended, uint amountRequested){
        if(amountSended < amountRequested)
            revert InsufficientSentAmount(amountRequested);
        _;
    }

    modifier positiveAmount(uint amount){
        require(amount > 0, "insert a positive value");
        _;
    }
    
    constructor(
        uint16 _initialPigeons,
        uint256 _initialPigeonsFixedScore,
        uint256 _birthFee,
        uint256 _renamingFee,
        uint256 _pubertyBlockPeriodInSecs,
        uint256 _cooldownBlockPeriodInSecs
    ){
        require(_initialPigeons > 0, "initial pigeons have to be > 0");
        require(_initialPigeonsFixedScore > 0, "initial score has to be greater than 0");
        require(_birthFee > 0, "birth fee has to be greater than 0");
        require(_renamingFee > 0, "renaming fee has to be greater than 0");
        require(_pubertyBlockPeriodInSecs > 0, "puberty block period has  to be greater than 0");
        require(_cooldownBlockPeriodInSecs > 0, "cooldown block period has to be greater than 0");
        manager = msg.sender;
        birthFee = _birthFee;
        renamingFee = _renamingFee;
        pubertyBlockPeriodInSecs = _pubertyBlockPeriodInSecs;
        cooldownBlockPeriodInSecs = _cooldownBlockPeriodInSecs;
        for(uint i = 0; i < _initialPigeons; i++){
            pigeons.push(Pigeon({name: "", geneticScore: _initialPigeonsFixedScore, generation: 0, firstParent: i,
                        secondParent: i, birthTime: block.timestamp, cooldownEndBlockTime: 0}));
            ownerOf[i] = manager;
        }
        balanceOf[manager] = _initialPigeons;
        totalSupply = _initialPigeons;
    }

    function pigeonBirth(uint256 firstParent, uint256 secondParent, string calldata name) 
            enoughAmount(msg.value, birthFee) validId(firstParent) validId(secondParent)
            external payable returns (uint256 _id){
        checkOwnerPigeon(msg.sender, firstParent);
        checkOwnerPigeon(msg.sender, secondParent); 
        if(firstParent == secondParent)
            revert ParentsCannotBeEqual();
        checkPubertyPeriod(firstParent);
        checkPubertyPeriod(secondParent);
        checkBlockPeriod(firstParent);
        checkBlockPeriod(secondParent);
        uint16 newGeneration = (pigeons[firstParent].generation > pigeons[secondParent].generation ? 
                            pigeons[firstParent].generation + 1 : pigeons[secondParent].generation + 1);
        uint newGeneticScore = getNewGeneticScore(firstParent, secondParent);
        _id = pigeons.length;
        pigeons.push(Pigeon({name: name, geneticScore: newGeneticScore, generation: newGeneration, 
                    firstParent: firstParent, secondParent: secondParent, birthTime: block.timestamp,
                    cooldownEndBlockTime: 0}));
        balanceOf[msg.sender]++;
        ownerOf[_id] = msg.sender;
        totalSupply++;
        pigeons[firstParent].cooldownEndBlockTime = block.timestamp + cooldownBlockPeriodInSecs;
        pigeons[secondParent].cooldownEndBlockTime = block.timestamp + cooldownBlockPeriodInSecs;
        emit Birth(_id, name, firstParent, secondParent, newGeneration);
    }

    function getPigeonData(uint256 _id) validId(_id) external view override returns (Pigeon memory){
        return pigeons[_id];
    }

    function renamePigeon(
        uint256 _id,
        string calldata _newName
    ) override validId(_id) enoughAmount(msg.value, renamingFee) external payable{
        checkOwnerPigeon(msg.sender, _id);
        require(bytes(_newName).length > 0, "insert a valid name");
        pigeons[_id].name = _newName;
    }

    function changeBirthFee(uint256 _newFee) onlyManager positiveAmount(_newFee) external override{
        birthFee = _newFee;
    }

    function changeRenamingFee(uint256 _newFee) onlyManager positiveAmount(_newFee) external override{
        renamingFee = _newFee;
    }

    function withdrawProfits(uint256 _amount) onlyManager positiveAmount(_amount) external override{
        require(address(this).balance >= _amount, "too much ether requested");
        payable(manager).transfer(_amount);
    }

    function transfer(address _to, uint256 _tokenId) validId(_tokenId) external override{
        require(_to != address(0), "insert a valid address");
        require(msg.sender != _to, "can't transfer token to yourself");
        checkOwnerPigeon(msg.sender, _tokenId);
        ownerOf[_tokenId] = _to;
        balanceOf[_to]++;
        balanceOf[msg.sender]--;
        emit Transfer(msg.sender, _to, _tokenId);
    }

    function checkPubertyPeriod(uint tokenId) internal view {
        if(block.timestamp <= pigeons[tokenId].birthTime + pubertyBlockPeriodInSecs)
            revert ParentStillInPubertyPeriod(tokenId, pigeons[tokenId].birthTime
                                             + pubertyBlockPeriodInSecs - block.timestamp);
    }

    function checkBlockPeriod(uint tokenId) internal view {
        if(pigeons[tokenId].cooldownEndBlockTime != 0 && 
        block.timestamp <= pigeons[tokenId].cooldownEndBlockTime)
            revert ParentStillInCooldownPeriod(tokenId, pigeons[tokenId].cooldownEndBlockTime  - block.timestamp);
    }

    function getNewGeneticScore(uint firstParent, uint secondParent) internal view returns (uint){
        uint randomVariation = uint256(keccak256(abi.encode(block.timestamp, block.prevrandao))) % 61;
        uint newGeneticScore = (pigeons[firstParent].geneticScore + pigeons[secondParent].geneticScore) / 2;
        newGeneticScore = (randomVariation <= 20 ? (newGeneticScore - (newGeneticScore * randomVariation / 100))
                        : (newGeneticScore + (newGeneticScore * (randomVariation - 20) / 100)));
        return newGeneticScore;
    }

    function checkOwnerPigeon(address user, uint tokenId) internal view {
         if(ownerOf[tokenId] != user)
            revert PigeonOwnerReservedAction();
    }
}