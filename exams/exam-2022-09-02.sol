// SPDX-License-Identifier: None

pragma solidity ^0.8.0;

import "exam-2022-09-02-specs.sol";

contract UnblindElection is UnblindElectionSpecs {

    uint immutable _candidationDays;
    uint immutable _votingDays;
    uint immutable _quorumPercent;
    address immutable president;
    uint creationTime;
    address[] votersList;
    address[] acceptedCandidatesList;
    mapping (address => uint) votesForCandidate;
    mapping (address => bool) voterHasVoted;
    mapping (address => bool) voterIsCandidate;
    uint numberOfVotes;
    bool closed;

    modifier onlyPresident{
        if(msg.sender != president)
            revert PresidentReservedAction();
        _;
    }

    modifier candidationPhase{
        if(block.timestamp > (creationTime + (_candidationDays)))
        //if(block.timestamp > (creationTime + (_candidationDays * 1 days)))
            revert CandidationPhaseAlreadyClosed();
        _;
    }

    modifier validAddress(address id){
        require(id != address(0), "insert a valid address");
        _;
    }

    modifier notEnded{
        require(block.timestamp <= (creationTime + ((_candidationDays + _votingDays))), "election closed");
        //require(block.timestamp <= (creationTime + ((_candidationDays + _votingDays) * 1 days)), "election closed");
        _;
    }



    constructor(uint candidationDays, uint votingDays, uint8 quorumPercent){
        require(candidationDays > 0, "insert candidation days > 0");
        require(votingDays > 0, "insert voting days > 0");
        require(quorumPercent < 100, "insert quorum percent < 100");
        president = msg.sender;
        _candidationDays = candidationDays;
        _votingDays = votingDays;
        _quorumPercent = quorumPercent;
        creationTime = block.timestamp;
    }

    function addVoter(address voter) onlyPresident validAddress(voter) notEnded external override {
        require(!addressInList(voter, votersList), "voter already exists");
        votersList.push(voter);
    }

    function addVoters(address[] calldata voters) onlyPresident notEnded external override {
        for(uint i = 0; i < voters.length; i++){
            require(voters[i] != address(0), "address not valid");
            require(!addressInList(voters[i], votersList), "a voter already exists");
            votersList.push(voters[i]);
        }
    }

    function candidateMySelf() candidationPhase external override{
        if(!addressInList(msg.sender, votersList))
            revert CandidateHasToBeAVoter();
        require(voterIsCandidate[msg.sender] == false, "u are already candidate");
        voterIsCandidate[msg.sender] = true;
    }

    function candidateSomeoneElse(address candidate) candidationPhase validAddress(candidate) external override{
        require(msg.sender != candidate, "u can't candidate yourself");
        if(!addressInList(candidate, votersList))
            revert CandidateHasToBeAVoter();
        require(voterIsCandidate[candidate] == false, "he is already candidate");
        voterIsCandidate[candidate] = true;
    }

    function acceptCandidation(address candidate) onlyPresident notEnded validAddress(candidate) external override{
        if(!voterIsCandidate[candidate])
            revert ItIsNotACandidate();
        require(!addressInList(candidate, acceptedCandidatesList), "candidate already accepted");
        acceptedCandidatesList.push(candidate);
        emit AcceptedCandidation(candidate);
    }

    function acceptCandidations(address[] calldata candidates) notEnded onlyPresident external override{
        for(uint i = 0; i < candidates.length; i++){
            if(!voterIsCandidate[candidates[i]])
                revert ItIsNotACandidate();
            require(!addressInList(candidates[i], acceptedCandidatesList), "candidate already accepted");
            acceptedCandidatesList.push(candidates[i]);
            emit AcceptedCandidation(candidates[i]);
        }
    }

    function getAcceptedCandidates() external view override returns (address[] memory candidates){
        candidates = acceptedCandidatesList;
    }
    
    function vote(address candidate) validAddress(candidate) external override{
        if (block.timestamp <= (creationTime + (_candidationDays)))
        //if(block.timestamp <= (creationTime + (_candidationDays * 1 days)))
            revert VotingPhaseNotYetOpen();
        if(block.timestamp > (creationTime + ((_candidationDays + _votingDays))))
        //if(block.timestamp > (creationTime + ((_candidationDays + _votingDays)* 1 days)))
            revert VotingPhaseAlreadyClosed();
        if(!addressInList(msg.sender, votersList))
            revert OnlyKnownVotersCanVote();
        if(!addressInList(candidate, acceptedCandidatesList))
            revert OnlyAcceptedCandidatesCanBeVoted();
        if(voterHasVoted[msg.sender])
            revert OnlyOneVotePerVoter();
        voterHasVoted[msg.sender] = true;
        votesForCandidate[candidate]++;
        numberOfVotes++;
    }

    function closeElection() onlyPresident external override returns (bool valid){
        require(!closed, "already closed");
        if(block.timestamp <= (creationTime + ((_candidationDays + _votingDays))))
        //if(block.timestamp <= (creationTime + ((_candidationDays + _votingDays) * 1 days)))
            revert VotingPhaseNotYetClosed();
        if(votersList.length == 0 || acceptedCandidatesList.length == 0 || numberOfVotes == 0 || !notExAequo()) 
            revert ElectionClosedWithAnInvalidResult();
        if (numberOfVotes * 100 < (votersList.length * _quorumPercent))
            revert ElectionClosedWithoutQuorum();
        (uint index, address id) = getWinner();    
        valid = true;
        closed = true;
        emit ElectionRegularlyClosed(id);
    }

    function addressInList(address id, address[] storage users) internal view returns(bool){
        for(uint i = 0; i < users.length; i++){
            if(users[i] == id)
                return true;
        }
        return false;
    }

    function notExAequo() internal view returns (bool){
        if(acceptedCandidatesList.length == 1)
            return true;
        (uint index, address id) = getWinner();
        for(uint i = 0; i < acceptedCandidatesList.length; i++){
            if(i != index && votesForCandidate[id] == votesForCandidate[acceptedCandidatesList[i]])
                return false;
        }
        return true;
    }

    function getWinner() internal view returns (uint index, address id){
        index = 0;
        id = acceptedCandidatesList[0];
        for(uint i = 1 ; i < acceptedCandidatesList.length; i++){
            if(votesForCandidate[acceptedCandidatesList[i]] > votesForCandidate[id]){
                index = i;
                id = acceptedCandidatesList[i];
            }
        }
    } 


}
