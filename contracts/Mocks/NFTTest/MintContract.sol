// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

import "erc721a/contracts/ERC721A.sol";
import "../../../utils/emitter/Emitter.sol";

contract MintContract is ERC721A, Emitter {

    address private channel;

    constructor() 
        ERC721A("test mint", "TESTMINT")
        {}


    /// @notice when handling muliple interfaces
    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC721A, Emitter) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    function setChannel(address _channel) external {
        channel = _channel;
    }

    function mint(uint256 qty) external {
        _mint(msg.sender, qty);
      
        broadcast(channel, "tokenMinted", abi.encode(msg.sender, qty));
        broadcast(channel, "purchaseMade", abi.encode(msg.sender, 1 ether));
    }
    
}


