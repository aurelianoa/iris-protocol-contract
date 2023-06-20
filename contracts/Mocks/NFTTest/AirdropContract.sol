// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;

import "erc721a/contracts/ERC721A.sol";
import { Listener } from "@aurelianoa/iris-channels/contracts/listener/Listener.sol";


contract AirdropContract is ERC721A, Listener {

    constructor() 
        ERC721A("Airdrop mint", "AIRDROP")
        {}

    function onReceivedMessage(address sender, string memory eventIndex) internal override {
        if(compareIndex(eventIndex, "tokenMinted")) {
            Message memory _lastMessage = lastMessages[sender];
            (address receiver, uint256 qty) = abi.decode(_lastMessage.data, (address, uint256));
            if(qty > 2) {
                _mint(receiver, 1);
            }
        }
    }

}
