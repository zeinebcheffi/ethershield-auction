// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AuctionBase} from "../AuctionBase.sol";

/// @dev VOLONTAIREMENT VULNÉRABLE : usage pédagogique uniquement.
/// @notice Enchère ouverte : le montant de chaque offre est visible dans le mempool
/// avant d'être incluse dans un bloc. Un attaquant peut copier l'offre et
/// surenchérir avec un gas price plus élevé pour passer devant (front-running).
contract OpenAuction is AuctionBase {
    mapping(address => uint256) public pendingReturns;

    // FAILLE : le montant de bid() est en clair dans la transaction, avant son
    // inclusion dans un bloc. Ce contrat ne fait rien pour le masquer.
    // Les remboursements utilisent le pull payment : ce n'est PAS la faille ici.

    /// @dev Crédite le remboursement au lieu de l'envoyer (pull payment).
    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        pendingReturns[bidder] += amount;
    }

    /// @dev Retrait par le bénéficiaire (CEI : solde remis à zéro et événement avant l'envoi).
    function withdraw() external {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "Rien a retirer");

        pendingReturns[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount);

        (bool ok,) = payable(msg.sender).call{value: amount}("");
        require(ok, "Retrait echoue");
    }

    /// @dev Clôture l'enchère. Le vendeur est crédité si la réserve est atteinte,
    /// sinon le meilleur enchérisseur est remboursé (pas de fonds bloqués).
    function endAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(!a.ended && !a.cancelled, "Enchere close");
        require(block.timestamp >= a.endTime, "Enchere encore active");

        a.ended = true;

        if (a.highestBidder != address(0) && a.highestBid >= a.reservePrice) {
            pendingReturns[a.seller] += a.highestBid;
            emit AuctionEnded(id, a.highestBidder, a.highestBid);
        } else {
            if (a.highestBidder != address(0)) {
                pendingReturns[a.highestBidder] += a.highestBid;
            }
            emit AuctionEnded(id, address(0), 0);
        }
    }

    /// @dev Annulation par le vendeur tant que l'enchère n'est pas close.
    function cancelAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(msg.sender == a.seller, "Seul le vendeur peut annuler");
        require(!a.ended && !a.cancelled, "Enchere close");

        a.cancelled = true;

        if (a.highestBidder != address(0)) {
            _refundPreviousBidder(a.highestBidder, a.highestBid);
        }
        emit AuctionCancelled(id);
    }
}
