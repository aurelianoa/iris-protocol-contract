// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

import "@openzeppelin/contracts/utils/introspection/IERC165.sol";

interface IEmitter is IERC165 {
    function broadcast(address _channel, string memory eventIndex) external;
    function broadcast(address _channel, string memory eventIndex, string memory message) external;
    function broadcast(address _channel, string memory eventIndex, bytes memory data) external;
    function broadcast(address _channel, string memory eventIndex, bytes memory data, string memory message) external;
}