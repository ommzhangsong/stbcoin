// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Script } from "forge-std/Script.sol";
import { console2 } from "forge-std/console2.sol";

import { STBToken } from "../src/STBToken.sol";
import { TwapOracle } from "../src/TwapOracle.sol";
import { OracleHub } from "../src/OracleHub.sol";
import { StableVault } from "../src/StableVault.sol";

import { MockAggregatorV3 } from "../test/mocks/MockAggregatorV3.sol";
import { MockERC20 } from "../test/mocks/MockERC20.sol";

contract DeployLocal is Script {
    uint256 private constant DEFAULT_ANVIL_PRIVATE_KEY =
        0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;

    struct Contracts {
        MockAggregatorV3 chainlink;
        MockERC20 weth;
        STBToken stb;
        TwapOracle twap;
        OracleHub oracleHub;
        StableVault vault;
    }

    function run() external {
        uint256 deployerPrivateKey = vm.envOr("PRIVATE_KEY", DEFAULT_ANVIL_PRIVATE_KEY);
        address owner = vm.addr(deployerPrivateKey);

        address keeper = vm.envOr("KEEPER_ADDRESS", owner);
        address oraclePublisher = vm.envOr("ORACLE_PUBLISHER", keeper);

        vm.startBroadcast(deployerPrivateKey);

        Contracts memory deployed = _deployContracts(
            owner,
            uint8(vm.envOr("CHAINLINK_DECIMALS", uint256(8))),
            int256(vm.envOr("CHAINLINK_INITIAL_PRICE", uint256(2_500e8)))
        );

        _configure(
            deployed,
            owner,
            keeper,
            oraclePublisher,
            vm.envOr("ENABLE_DEMO_MODE", true),
            vm.envOr("DEMO_PRICE_E18", uint256(2_500e18))
        );

        _seedWeth(
            deployed.weth,
            owner,
            keeper,
            vm.envOr("MINT_WETH_TO_OWNER", uint256(1_000e18)),
            vm.envOr("MINT_WETH_TO_KEEPER", uint256(1_000e18))
        );

        deployed.oracleHub.transferOwnership(address(deployed.vault));

        vm.stopBroadcast();

        _printEnv(owner, keeper, oraclePublisher, deployed);
    }

    function _deployContracts(address owner, uint8 chainlinkDecimals, int256 chainlinkInitialPrice)
        internal
        returns (Contracts memory deployed)
    {
        deployed.chainlink = new MockAggregatorV3(chainlinkDecimals, chainlinkInitialPrice);
        deployed.weth = new MockERC20("Wrapped Ether", "WETH", 18);
        deployed.stb = new STBToken(owner);
        deployed.twap = new TwapOracle(owner);
        deployed.oracleHub =
            new OracleHub(owner, address(deployed.chainlink), address(deployed.twap));
        deployed.vault = new StableVault(
            owner, address(deployed.weth), address(deployed.stb), address(deployed.oracleHub)
        );
        deployed.stb.setVault(address(deployed.vault));
    }

    function _configure(
        Contracts memory deployed,
        address owner,
        address keeper,
        address oraclePublisher,
        bool enableDemoMode,
        uint256 demoPriceE18
    ) internal {
        deployed.twap.setPublisher(owner, true);
        if (oraclePublisher != owner) {
            deployed.twap.setPublisher(oraclePublisher, true);
        }

        deployed.vault.setKeeper(owner, true);
        if (keeper != owner) {
            deployed.vault.setKeeper(keeper, true);
        }

        if (enableDemoMode) {
            deployed.vault.setDemoMode(true);
            if (demoPriceE18 > 0) {
                deployed.vault.setDemoPrice(demoPriceE18);
            }
        }
    }

    function _seedWeth(
        MockERC20 weth,
        address owner,
        address keeper,
        uint256 mintWethToOwner,
        uint256 mintWethToKeeper
    ) internal {
        if (mintWethToOwner > 0) {
            weth.mint(owner, mintWethToOwner);
        }
        if (mintWethToKeeper > 0) {
            weth.mint(keeper, mintWethToKeeper);
        }
    }

    function _printEnv(
        address owner,
        address keeper,
        address oraclePublisher,
        Contracts memory deployed
    ) internal view {
        console2.log("=== Local Deployment Complete ===");
        console2.log("OWNER:", owner);
        console2.log("KEEPER:", keeper);
        console2.log("ORACLE_PUBLISHER:", oraclePublisher);
        console2.log("MOCK_CHAINLINK:", address(deployed.chainlink));
        console2.log("WETH:", address(deployed.weth));
        console2.log("STB:", address(deployed.stb));
        console2.log("TWAP_ORACLE:", address(deployed.twap));
        console2.log("ORACLE_HUB:", address(deployed.oracleHub));
        console2.log("STABLE_VAULT:", address(deployed.vault));

        console2.log("--- frontend/.env ---");
        console2.log("VITE_CHAIN_MODE=local");
        console2.log("VITE_RPC_URL=http://127.0.0.1:8545");
        console2.log("VITE_STABLE_VAULT_ADDRESS=%s", address(deployed.vault));
        console2.log("VITE_ORACLE_HUB_ADDRESS=%s", address(deployed.oracleHub));
        console2.log("VITE_STB_TOKEN_ADDRESS=%s", address(deployed.stb));
        console2.log("VITE_WETH_ADDRESS=%s", address(deployed.weth));
        console2.log("VITE_BACKEND_URL=http://localhost:8081");

        console2.log("--- backend/.env ---");
        console2.log("PORT=8081");
        console2.log("RPC_URL=http://127.0.0.1:8545");
        console2.log("CHAIN_ID=31337");
        console2.log("START_BLOCK=0");
        console2.log("STABLE_VAULT_ADDRESS=%s", address(deployed.vault));
        console2.log("ORACLE_HUB_ADDRESS=%s", address(deployed.oracleHub));
        console2.log("TWAP_ORACLE_ADDRESS=%s", address(deployed.twap));
        console2.log("STB_TOKEN_ADDRESS=%s", address(deployed.stb));
        console2.log("KEEPER_PRIVATE_KEY=<anvil account private key>");
    }
}
