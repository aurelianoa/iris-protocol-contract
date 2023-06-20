// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;

import "erc721a/contracts/ERC721A.sol";
import { Emitter } from "@aurelianoa/iris-channels/contracts/emitter/Emitter.sol";

contract MintContract is ERC721A, Emitter {

    address private channel;

    constructor() 
        ERC721A("test mint", "TESTMINT")
        {}

    function setChannel(address _channel) external {
        channel = _channel;
    }

    function mint(uint256 qty) external {
        _mint(msg.sender, qty);
      
        broadcast(channel, "tokenMinted", abi.encode(msg.sender, qty));
        broadcast(channel, "purchaseMade", abi.encode(msg.sender, 1 ether));
    }
    
}


