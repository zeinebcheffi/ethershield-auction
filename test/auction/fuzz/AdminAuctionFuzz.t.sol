// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {AdminAuctionSecure} from "../../../src/auction/patched/AdminAuctionSecure.sol";

contract AdminAuctionFuzzTest is Test {
    AdminAuctionSecure auction;

    function setUp() public {
        // address(this) deploie -> il est admin.
        auction = new AdminAuctionSecure();
    }

    // Quelle que soit la valeur tiree au hasard, feeBps ne depasse jamais le plafond :
    // sous le plafond c'est accepte, au-dessus c'est refuse.
    function testFuzz_SetFeeRespectsCap(uint256 newFee) public {
        if (newFee <= auction.MAX_FEE_BPS()) {
            auction.setFee(newFee);
            assertEq(auction.feeBps(), newFee);
        } else {
            vm.expectRevert("Frais trop eleves");
            auction.setFee(newFee);
        }
        assertLe(auction.feeBps(), auction.MAX_FEE_BPS());
    }

    // Aucune adresse non-admin ne peut modifier les frais, quelle que soit l'adresse tiree.
    function testFuzz_NonAdminCannotSetFee(address caller, uint256 newFee) public {
        vm.assume(caller != address(this)); // address(this) est l'admin
        vm.prank(caller);
        vm.expectRevert();
        auction.setFee(newFee);
    }
}
