// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AuctionBase} from "../AuctionBase.sol";

/// @dev Version CORRIGÉE : enchère scellée (commit-reveal).
/// @notice Les offres restent cachées pendant la phase de commit. Le hash inclut
/// l'adresse de l'enchérisseur : une offre ne peut pas être copiée par un autre.
contract SealedAuction is AuctionBase {
    uint256 public constant REVEAL_WINDOW = 1 hours;

    mapping(uint256 => mapping(address => bytes32)) public commitments;
    mapping(uint256 => mapping(address => uint256)) public deposits;
    mapping(uint256 => mapping(address => bool)) public revealed;
    mapping(address => uint256) public pendingReturns;

    /// @dev bid() est désactivé : il faut passer par commit puis reveal.
    function bid(uint256) public payable override {
        revert("Utiliser commitBid puis revealBid");
    }

    /// @notice Phase de commit : on envoie un hash et un dépôt d'au moins la réserve.
    // CORRECTIF : le montant n'apparaît jamais en clair dans la transaction.
    function commitBid(uint256 id, bytes32 commitment) external payable {
        Auction storage a = auctions[id];
        require(a.seller != address(0), "Enchere inexistante");
        require(!a.ended && !a.cancelled, "Enchere close");
        require(block.timestamp < a.endTime, "Phase de commit terminee");
        require(commitments[id][msg.sender] == bytes32(0), "Deja commit");
        require(msg.value >= a.reservePrice, "Depot insuffisant");

        commitments[id][msg.sender] = commitment;
        deposits[id][msg.sender] = msg.value;
    }

    /// @notice Phase de reveal : le contrat vérifie que le montant correspond au hash.
    // CORRECTIF : l'adresse est dans le hash, donc copier le commit d'un autre échoue.
    function revealBid(uint256 id, uint256 amount, bytes32 salt) external {
        Auction storage a = auctions[id];
        require(!a.ended && !a.cancelled, "Enchere close");
        require(block.timestamp >= a.endTime, "Reveal pas encore ouvert");
        require(block.timestamp < a.endTime + REVEAL_WINDOW, "Phase de reveal terminee");
        require(commitments[id][msg.sender] != bytes32(0), "Aucun commit");
        require(!revealed[id][msg.sender], "Deja revele");

        bytes32 expected = keccak256(abi.encode(id, msg.sender, amount, salt));
        require(expected == commitments[id][msg.sender], "Commitment invalide");
        require(amount >= a.reservePrice, "Offre sous la reserve");
        require(amount <= deposits[id][msg.sender], "Depot insuffisant");
        require(amount > a.highestBid, "Offre trop basse");

        revealed[id][msg.sender] = true;

        // L'ancien meilleur enchérisseur récupère son dépôt
        address previous = a.highestBidder;
        if (previous != address(0)) {
            _refundPreviousBidder(previous, deposits[id][previous]);
            deposits[id][previous] = 0;
        }

        a.highestBidder = msg.sender;
        a.highestBid = amount;
        emit BidPlaced(id, msg.sender, amount);
    }

    /// @notice Clôture après la fin de la phase de reveal.
    function endAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(!a.ended && !a.cancelled, "Enchere close");
        require(block.timestamp >= a.endTime + REVEAL_WINDOW, "Reveal en cours");

        a.ended = true;
        address winner = a.highestBidder;

        if (winner != address(0)) {
            uint256 winAmount = a.highestBid;
            uint256 winDeposit = deposits[id][winner];
            deposits[id][winner] = 0;

            pendingReturns[a.seller] += winAmount;
            pendingReturns[winner] += winDeposit - winAmount;
        }
        emit AuctionEnded(id, winner, a.highestBid);
    }

    /// @notice Annulation par le vendeur, possible uniquement avant la fin du commit.
    function cancelAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(msg.sender == a.seller, "Seul le vendeur peut annuler");
        require(!a.ended && !a.cancelled, "Enchere close");
        require(block.timestamp < a.endTime, "Enchere deja en reveal");

        a.cancelled = true;
        emit AuctionCancelled(id);
    }

    /// @notice Récupère un dépôt sans offre révélée, une fois l'enchère close ou annulée.
    // LIMITE : pas de pénalité pour un commit non révélé.
    function claimDeposit(uint256 id) external {
        Auction storage a = auctions[id];
        require(a.ended || a.cancelled, "Enchere encore ouverte");
        require(!revealed[id][msg.sender], "Offre revelee");

        uint256 amount = deposits[id][msg.sender];
        require(amount > 0, "Rien a recuperer");
        deposits[id][msg.sender] = 0;
        pendingReturns[msg.sender] += amount;
    }

    /// @dev Crédite le remboursement (pull payment).
    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        pendingReturns[bidder] += amount;
    }

    /// @notice Retrait par le bénéficiaire (CEI).
    function withdraw() external {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "Rien a retirer");

        pendingReturns[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount);

        (bool ok,) = payable(msg.sender).call{value: amount}("");
        require(ok, "Retrait echoue");
    }
}
