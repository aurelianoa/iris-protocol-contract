// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

interface IEmitter {
    function broadcast(address _channel, string memory eventIndex) external;
    function broadcast(address _channel, string memory eventIndex, string memory message) external;
    function broadcast(address _channel, string memory eventIndex, bytes memory data) external;
    function broadcast(address _channel, string memory eventIndex, bytes memory data, string memory message) external;
    function supportsIEmitterInterface(bytes4 interfaceId) external view returns (bool);
}