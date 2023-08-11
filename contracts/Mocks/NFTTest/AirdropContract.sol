// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;

import "erc721a/contracts/ERC721A.sol";
import { Listener } from "@aurelianoa/iris-channels/contracts/listener/Listener.sol";


contract AirdropContract is ERC721A, Listener {

    constructor() 
        ERC721A("Airdrop mint", "AIRDROP")
        {}

    function onReceivedMessage(address sender, string memory eventIndex, bytes memory data) internal override {
        if(isChannelAvailable(sender) &&  compareIndex(eventIndex, "tokenMinted")) {
            (address receiver, uint256 qty) = abi.decode(data, (address, uint256));
            if(qty > 2) {
                _mint(receiver, 1);
            }
        }
    }

}
