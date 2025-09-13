// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2021-07-12-specs.sol";

contract CorporateManagement is CorporateManagementSpecs {

    struct Proposal{
        ProposalCategory proposalCategory;
        address proposer;
        address[] voters;
        bool accepted;
        string descr;
    }

    struct Associate{
        bool registered;
        uint share;
    }

    mapping(address => bool) public override isAssociated;
    bool public override isDissoluted;
    address immutable creator;
    uint immutable minShare;
    mapping (address => Associate) associates;
    mapping (uint => Proposal) proposals;
    uint totalShares;
    uint nProposals;
    uint numberOfAssociates;

    modifier onlyAssociates{
        require(isAssociated[msg.sender], "you have to be associated");
        _;
    }

    modifier notDissoluted{
        require(!isDissoluted, "society is in dissolution");
        _;
    }

    constructor(uint minimumAssociatingShare) payable{
        require(minimumAssociatingShare > 0, "insert a value greater than 0");
        require(msg.value >= minimumAssociatingShare, "insert enough fee");
        minShare = minimumAssociatingShare;
        creator = msg.sender;
        isAssociated[creator] = true;
        associates[creator].registered = true;
        associates[creator].share = msg.value;
        totalShares+= msg.value;
        numberOfAssociates++;
        emit AcceptedAssociate(creator);
    } 

    function depositFunds() notDissoluted external payable{
        require(msg.value > 0, "insert a value greater than 0");
        if(associates[msg.sender].registered){
            associates[msg.sender].share+= msg.value;
            if(isAssociated[msg.sender])
                totalShares+= msg.value;
        }
        else{
            require(msg.value >= minShare, "insert a share greater than min share");
            proposals[nProposals] = Proposal({proposalCategory: ProposalCategory.NewAssociationAcceptance, 
                    voters: new address[](0), accepted: false, descr: "", proposer: msg.sender});
            associates[msg.sender].registered = true;
            associates[msg.sender].share = msg.value;
            emit NewAssociateCandidate(nProposals++, msg.sender);
        }
    }

    function voteProposal(uint proposalId) notDissoluted onlyAssociates external{
        require(proposalId < nProposals, "Insert a valid proposal id");
        require(proposals[proposalId].accepted == false, "proposal already accepted");
        require(!alreadyVoted(proposalId), "u already voted for this proposal");
        proposals[proposalId].voters.push(msg.sender);
        checkAcceptation(proposalId);
    }

    function depositGenericProposal(string calldata description) notDissoluted onlyAssociates external{
        require(bytes(description).length > 0, "insert a valid description");
        proposals[nProposals] = Proposal({proposalCategory: ProposalCategory.Generic, 
                                voters: new address[](0), accepted: false, descr: description, proposer: msg.sender});
        emit NewGenericProposal(nProposals++, description);
    }

    function depositDissolutionProposal() notDissoluted onlyAssociates external{
        proposals[nProposals] = Proposal({proposalCategory: ProposalCategory.CorporateDissolution,
                             voters: new address[](0), accepted: false, descr: "", proposer: msg.sender});
        emit NewDissolutionProposal(nProposals++);
    }   

    function requestShareRefunding() external{
        require(isDissoluted, "society is not in dissolution");
        require(associates[msg.sender].registered, "you are not a candidate/associate");
        require(associates[msg.sender].share > 0, "u already refund share");
        uint assShare = associates[msg.sender].share;
        associates[msg.sender].share = 0;
        payable(msg.sender).transfer(assShare);
        if(isAssociated[msg.sender])
            totalShares-= assShare;
        if (address(this).balance == 0) 
            selfdestruct(payable(creator));
        
    }

    function alreadyVoted(uint idProposal) internal view returns (bool){
        Proposal storage p = proposals[idProposal];
        for(uint i = 0; i < p.voters.length; i++){
            if(p.voters[i] == msg.sender)
                return true;
        }
        return false;
    }

    function checkAcceptation(uint proposalId) internal {
        Proposal storage p = proposals[proposalId];
        if(p.proposalCategory == ProposalCategory.CorporateDissolution){
            if(p.voters.length == numberOfAssociates){
                isDissoluted = true;
                p.accepted = true;
                emit AcceptedCorporateDissolution();
            }
        }
        else if(p.proposalCategory == ProposalCategory.Generic){
            if(checkMajority(proposalId)){
                p.accepted = true;
                emit AcceptedGenericProposal(p.descr);
            }          
       }
       else if(p.proposalCategory == ProposalCategory.NewAssociationAcceptance){
            if(checkMajority(proposalId)){
                isAssociated[p.proposer] = true;
                p.accepted = true;
                numberOfAssociates++;
                totalShares+= associates[p.proposer].share;
                emit AcceptedAssociate(p.proposer);
            }
       }
    }

    function checkMajority(uint proposalId) internal view returns (bool){
        Proposal storage p = proposals[proposalId];
        uint shareVoted;
        for(uint i = 0; i < p.voters.length; i++)
            shareVoted+= associates[p.voters[i]].share;
        if(shareVoted > totalShares/2)
            return true;
        return false;
    }

}