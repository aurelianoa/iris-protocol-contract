// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

interface IListener {
    function listen(address sender, string memory eventIndex) external;
    function listen(address sender, string memory eventIndex, string memory message) external;
    function listen(address sender, string memory eventIndex, bytes memory data) external;
    function listen(address sender, string memory eventIndex, bytes memory data, string memory message) external;
    function supportsIListenerInterface(bytes4 interfaceId) external view returns (bool);
} 