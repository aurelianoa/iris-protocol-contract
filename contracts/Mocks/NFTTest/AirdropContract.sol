// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

import "erc721a/contracts/ERC721A.sol";
import "../../../utils/listener/Listener.sol";


contract AirdropContract is ERC721A, Listener {

    constructor() 
        ERC721A("Airdrop mint", "AIRDROP")
        {}


    /// @notice when handling muliple interfaces
    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC721A, Listener) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    function onReceivedMessage(address sender, string memory eventIndex) internal override {
        if(compareIndex(eventIndex, "tokenMinted")){
            Message memory _lastMessage = lastMessages[sender];
            (address receiver, uint256 qty) = abi.decode(_lastMessage.data, (address, uint256));
            if(qty > 2) {
                _mint(receiver, 1);
            }
        }
    }

}
