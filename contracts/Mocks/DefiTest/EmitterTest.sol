// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

import "../../../utils/emitter/Emitter.sol";

contract EmitterTest is Emitter {
    
    function testBroadcast(address channel, string memory eventIndex, string memory message) external {
        super.broadcast(channel, eventIndex, message);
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