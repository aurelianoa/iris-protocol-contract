// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;

import "../utils/listener/Listener.sol";

contract ListenerTest is Listener {
    
    string public message;

    function listen(address sender, string memory eventIndex, string memory _message) public override {
        super.listen(sender, eventIndex, message);
        if(compareIndex(eventIndex , "testIrisEvent")) {
            message = _message;
        }
    }

    function getLastMessageWithData(address sender) external view returns (bool) {
        Message memory _lastMessage = lastMessages[sender];
        uint256 number;
        string memory _string;
        address _address;
        (number, _string, _address) = abi.decode(_lastMessage.data, (uint256, string, address));

        if(number == 100 && keccak256(abi.encodePacked((_string))) == keccak256(abi.encodePacked(("Hello world"))) &&  _address == sender) {
            return true;
        }
        return false;
    }

    function getReceivedMessage() external view returns (string memory) {
        return message;
    }
}