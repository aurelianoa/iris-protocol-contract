// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

import "@openzeppelin/contracts/utils/introspection/IERC165.sol";

interface IListener is IERC165 {
    function listen(address sender, string memory eventIndex) external;
    function listen(address sender, string memory eventIndex, string memory message) external;
    function listen(address sender, string memory eventIndex, bytes memory data) external;
    function listen(address sender, string memory eventIndex, bytes memory data, string memory message) external;
} 