// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

interface IChannel {
    function broadcast(string memory eventIndex) external;
    function broadcast(string memory eventIndex, string memory message) external;
    function broadcast(string memory eventIndex, bytes memory data) external;
    function broadcast(string memory eventIndex, bytes memory data, string memory message) external;
}