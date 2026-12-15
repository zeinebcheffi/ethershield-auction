// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {DoSAuction} from "../auction/vulnerable/DoSAuction.sol";

/// @title RejectingBidder
/// @notice Simule un attaquant qui refuse les remboursements en ETH.
contract RejectingBidder {
    DoSAuction public auction;

    constructor(DoSAuction _auction) {
        auction = _auction;
    }

    /// @notice Place une premiere enchere depuis le contrat attaquant.
    function placeBid(uint256 id) external payable {
        auction.bid{value: msg.value}(id);
    }

    /// @notice Refuse volontairement tout remboursement en ETH.
    receive() external payable {
        revert("ETH refuse");
    }
}
