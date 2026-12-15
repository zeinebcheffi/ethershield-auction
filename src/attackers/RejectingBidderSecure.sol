// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {DoSAuctionSecure} from "../auction/patched/DoSAuctionSecure.sol";

/// @title RejectingBidderSecure
/// @notice Simule un attaquant qui refuse les remboursements en ETH.
contract RejectingBidderSecure {
    DoSAuctionSecure public auction;

    constructor(DoSAuctionSecure _auction) {
        auction = _auction;
    }

    /// @notice Place une enchere depuis le contrat attaquant.
    function placeBid(uint256 id) external payable {
        auction.bid{value: msg.value}(id);
    }

    /// @notice Refuse volontairement tout transfert d'ETH.
    receive() external payable {
        revert("ETH refuse");
    }
}