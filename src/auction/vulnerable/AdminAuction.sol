// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AuctionBase} from "../AuctionBase.sol";

/// @dev VOLONTAIREMENT VULNÉRABLE : usage pédagogique uniquement.
contract AdminAuction is AuctionBase {
    // Fonds que chaque adresse peut retirer (remboursements, produit de vente...)
    mapping(address => uint256) public pendingReturns;

    // Remboursement en "pull" : on credite seulement, on n'envoie pas ici.
    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        pendingReturns[bidder] += amount;
    }

    // FAILLE (reentrancy) : l'ETH est envoye AVANT la remise a zero du solde.
    // Un contrat attaquant peut rappeler withdraw() depuis son receive() et etre paye plusieurs fois.
    function withdraw() external {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "Rien a retirer");

        (bool ok,) = msg.sender.call{value: amount}(""); // FAILLE : appel externe avant la mise a jour
        require(ok, "Transfert echoue");

        pendingReturns[msg.sender] = 0; // trop tard : la remise a zero arrive apres l'appel externe
        emit Withdrawn(msg.sender, amount);
    }

    // Coquilles vides pour que ca compile (AuctionBase les declare abstraites).
    // On les remplira a l'etape 2 (access control).
    function endAuction(uint256 id) public override {}
    function cancelAuction(uint256 id) public override {}
}