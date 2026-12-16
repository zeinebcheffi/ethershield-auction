// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {AuctionBase} from "../AuctionBase.sol";

/// @notice Version corrigee d'AdminAuction.
///         Reentrancy : Checks-Effects-Interactions + ReentrancyGuard.
///         Access control : roles OpenZeppelin, endAuction apres endTime seulement, frais plafonnes.
contract AdminAuctionSecure is AuctionBase, AccessControl, ReentrancyGuard {
    uint256 public constant BPS = 10_000;
    uint256 public constant MAX_FEE_BPS = 1_000; // CORRECTIF : plafond de 10 %
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    address public feeRecipient;
    uint256 public feeBps = 250;

    mapping(address => uint256) public pendingReturns;

    event FeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);
    event FeeRecipientUpdated(address oldRecipient, address newRecipient);

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        feeRecipient = msg.sender;
    }

    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        pendingReturns[bidder] += amount;
    }

    // CORRECTIF : seuls le vendeur ou un admin, et seulement apres endTime.
    function endAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(a.seller != address(0), "Enchere inexistante");
        require(msg.sender == a.seller || hasRole(ADMIN_ROLE, msg.sender), "Non autorise");
        require(block.timestamp >= a.endTime, "Enchere en cours");
        require(!a.ended && !a.cancelled, "Enchere close");

        a.ended = true;
        _settle(a);
        emit AuctionEnded(id, a.highestBidder, a.highestBid);
    }

    function cancelAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(msg.sender == a.seller, "Reserve au vendeur");
        require(!a.ended && !a.cancelled, "Enchere close");

        a.cancelled = true;
        if (a.highestBidder != address(0)) {
            pendingReturns[a.highestBidder] += a.highestBid;
        }
        emit AuctionCancelled(id);
    }

    // CORRECTIF : reserve a ADMIN_ROLE, plafonne a MAX_FEE_BPS.
    function setFee(uint256 newFeeBps) external onlyRole(ADMIN_ROLE) {
        require(newFeeBps <= MAX_FEE_BPS, "Frais trop eleves");
        emit FeeUpdated(feeBps, newFeeBps);
        feeBps = newFeeBps;
    }

    // CORRECTIF : reserve a ADMIN_ROLE, adresse nulle refusee.
    function setFeeRecipient(address newRecipient) external onlyRole(ADMIN_ROLE) {
        require(newRecipient != address(0), "Adresse nulle");
        emit FeeRecipientUpdated(feeRecipient, newRecipient);
        feeRecipient = newRecipient;
    }

    // CORRECTIF : Checks-Effects-Interactions + nonReentrant.
    function withdraw() external nonReentrant {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "Rien a retirer");

        pendingReturns[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount); // emis avant l'interaction

        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Transfert echoue");
    }

    function _settle(Auction storage a) internal {
        if (a.highestBidder == address(0)) return;

        if (a.highestBid >= a.reservePrice) {
            uint256 fee = (a.highestBid * feeBps) / BPS;
            pendingReturns[a.seller] += a.highestBid - fee;
            pendingReturns[feeRecipient] += fee;
        } else {
            pendingReturns[a.highestBidder] += a.highestBid;
        }
    }
}
