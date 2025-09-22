// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;

import { Channel } from "@aurelianoa/iris-channels/contracts/channel/Channel.sol";

contract EmitterTest is Channel {
    
    function testBroadcast(address channel, string memory eventIndex) external {
        super.broadcast(channel, eventIndex, "");
    }

    function testBroadcastWithData(address channel, string memory eventIndex) external {
        uint256 value = 100;
        string memory name = "Hello world";
        address myContract = address(this);
        bytes memory data = abi.encode(value, name, myContract);

        super.broadcast(channel, eventIndex, data);
    }

    function testBroadcastPayable(address channel, string memory eventIndex, address receiver, uint256 ammount) external {
        bytes memory data = abi.encode(receiver, ammount);
        super.broadcast(channel, eventIndex, data);
    }

}