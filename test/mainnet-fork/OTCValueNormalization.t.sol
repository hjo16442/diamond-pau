// SPDX-License-Identifier: AGPL-3.0-or-later
pragma solidity ^0.8.34;

// Isolated regression / threat-model test for OTC decimal normalization.
// This test demonstrates token-unit accounting only. The mock token's assumed
// market value is deliberately external to the contract and is NOT an oracle claim.
import { OTC_TestBase, ERC20 } from "./OTC.t.sol";
import { Ethereum } from "../../lib/spark-address-registry/src/Ethereum.sol";

contract OTC_ValueNormalization_Research_Tests is OTC_TestBase {

    function test_claimOfDifferent18DecimalAssetCanSatisfyUSDSReturnThreshold() external {
        ERC20 lowValueToken = new ERC20(18);

        vm.startPrank(Ethereum.SPARK_PROXY);
        mainnetController.otc_setBuffer(exchange, address(otcBuffer));
        rateLimits.setRateLimitData(
            mainnetController.otc_getSendRateLimitKey(exchange, Ethereum.USDS),
            10_000_000e18,
            0
        );
        rateLimits.setRateLimitData(
            mainnetController.otc_getClaimRateLimitKey(exchange, address(lowValueToken)),
            type(uint256).max,
            0
        );
        otcBuffer.approve(address(lowValueToken), type(uint256).max);
        vm.stopPrank();

        deal(Ethereum.USDS, address(almProxy), 10_000_000e18);

        // Send $10m-equivalent stablecoin units to the OTC exchange.
        vm.prank(allocator);
        mainnetController.otc_send(exchange, Ethereum.USDS, 10_000_000e18);

        // The contract normalizes by decimals only. It has no price feed or
        // asset-pair binding here, so 9.995m units of this 18-decimal mock
        // contribute 9.995m normalized units regardless of their market price.
        lowValueToken.mint(address(otcBuffer), 9_995_000e18);

        vm.prank(allocator);
        mainnetController.otc_claim(exchange, address(lowValueToken));

        assertEq(
            mainnetController.otc_getClaimWithRecharge(exchange),
            9_995_000e18
        );
        assertTrue(mainnetController.otc_getIsSwapReady(exchange));
    }
}
