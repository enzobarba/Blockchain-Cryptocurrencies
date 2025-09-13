// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2022-07-14-specs.sol";

contract AuctionManager is AuctionManagerSpecs {

    struct Auction{
        uint creationTime;
        address[] bidders;
        uint[] bids;
    }

    uint[] auctionsOngoing;
    mapping(uint => string) public override auctionDescription;
    mapping(uint => uint) public override auctionMinimumBid;
    mapping(uint => uint) public override auctionExpiration;
    mapping(uint => address) public override auctionBeneficiary;
    mapping(uint => AuctionState) public override auctionState;
    mapping(uint => uint) public override auctionHighestBid;
    mapping(uint => address) public override auctionHighestBidder;
    uint[] auctions;
    mapping (uint => Auction) auctionsMap;
    address immutable manager;

    modifier auctionExists(uint id){
        if(id >= auctions.length)
            revert AuctionNotExisting();
        _;
    }

    modifier auctionOngoing(uint id){
        if(auctionState[id] != AuctionState.Ongoing)
            revert AuctionAlreadyEnded(auctionState[id]);
        _;
    }

    modifier notExpired (uint id){
        require(block.timestamp <= (auctionsMap[id].creationTime + (auctionExpiration[id])), "to finalize");
        //require(block.timestamp <= (auctionsMap[id].creationTime + (auctionExpiration[id]*60*60)), "to finalize");
        _;
    }

    constructor(){
        manager = msg.sender;
    }
  
    function idsOfOngoingAuctions() override external view returns (uint[] memory ids){
        ids = auctionsOngoing;
    }
 
    function createNewAuction(string memory description, uint minimumBid, uint expirationInHours) override external returns (uint id){
       
        require(bytes(description).length > 0, "insert a valid description");
        require(minimumBid > 0, "insert a minimum bid greater than 0");
        require(expirationInHours > 0, "insert a expiration in hours greater than 0");
        id = auctions.length;
        auctions.push(id);
        auctionsOngoing.push(id);
        auctionDescription[id] = description;
        auctionMinimumBid[id] = minimumBid;
        auctionExpiration[id] = expirationInHours;
        auctionBeneficiary[id] = msg.sender;
        auctionState[id] = AuctionState.Ongoing;
        auctionsMap[id].creationTime = block.timestamp;
        emit NewAuction(description, minimumBid, expirationInHours);

    }
    
    function bidOnAuction(uint id) external payable auctionExists(id)
            auctionOngoing(id) notExpired(id) override returns (bool isHighest){
        require(msg.value > 0, "insert a postive number of wei");
        int bidderIndex = -1;
        Auction storage a = auctionsMap[id];
        for(uint i = 0; i < a.bidders.length; i++){
            if(a.bidders[i] == msg.sender)
                bidderIndex = int(i);
        }
        if(bidderIndex == -1){
            if(msg.value < auctionMinimumBid[id])
                revert BidNotAboveMinimum(auctionMinimumBid[id]);
            a.bids.push(msg.value);
            a.bidders.push(msg.sender);
            bidderIndex = int(a.bidders.length - 1);
        }
        else{
            a.bids[uint(bidderIndex)]+= msg.value;
        }
        if(a.bids[uint(bidderIndex)] > auctionHighestBid[id]){
            auctionHighestBid[id] = a.bids[uint(bidderIndex)];
            auctionHighestBidder[id] = msg.sender;
            emit NewHighestBid(id, msg.sender,a.bids[uint(bidderIndex)]);
            return true;
        }
        else 
            return false;
    }


    function finalizeAuction(uint id) override external
            auctionExists(id){
        if(block.timestamp <= (auctionsMap[id].creationTime + (auctionExpiration[id])))
        //if(block.timestamp <= (auctionsMap[id].creationTime + (auctionExpiration[id]*60*60)))
            revert AuctionToFinalizeNotYetEnded((auctionsMap[id].creationTime + (auctionExpiration[id]*60*60)) - block.timestamp);
        if(auctionState[id] != AuctionState.Ongoing)
            revert AuctionToFinalizeAlreadyFinalized();
        Auction storage a = auctionsMap[id];        
        if(a.bids.length == 0){
            auctionState[id] = AuctionState.Expired;
            emit AuctionExpiredWithoutWinner(id);
        }
        else{
            payable(auctionBeneficiary[id]).transfer(auctionHighestBid[id]);
            for(uint i = 0; i < a.bids.length; i++){
                if(a.bidders[i] != auctionHighestBidder[id])
                    payable(a.bidders[i]).transfer(a.bids[i]);
            }
            auctionState[id] = AuctionState.EndedWithWinner;
            emit AuctionEndedWithWinner(id, auctionHighestBidder[id], auctionHighestBid[id]);
        }
        deleteAuctionOngoing(id);
    }

    function cancelAuction(uint id) override external
            auctionExists(id) auctionOngoing(id) notExpired(id){
        require(manager == msg.sender, "u are not the manager, u can't call this method");
        auctionState[id] = AuctionState.Canceled;
        Auction storage a = auctionsMap[id];
        for(uint i = 0; i < a.bids.length; i++){
            payable(a.bidders[i]).transfer(a.bids[i]);
        }
        deleteAuctionOngoing(id);
    }

    function deleteAuctionOngoing(uint id) internal {
        uint indexAuction;
        for(uint i = 0; i < auctionsOngoing.length; i++){
            if(auctionsOngoing[i] == id)
                indexAuction = i;
        }
        auctionsOngoing[indexAuction] = auctionsOngoing[auctionsOngoing.length - 1];
        auctionsOngoing.pop();
    }

}
  