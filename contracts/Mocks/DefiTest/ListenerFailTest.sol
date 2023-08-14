// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;

import { Listener } from "@aurelianoa/iris-channels/contracts/listener/Listener.sol";

contract ListenerFailTest is Listener {

    error TransferError(address, uint256);

    address private owner;

    constructor () {
        owner = msg.sender;
    }

    function middleware() internal virtual override returns (bool) {
        return msg.sender == owner;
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

    function getReceivedMessage(address sender) external view returns (string memory) {
        Message memory _lastMessage = lastMessages[sender];
        if(compareIndex(_lastMessage.eventIndex, "testIrisEvent")) {
            string memory _string;
            (_string) = abi.decode(_lastMessage.data, (string));
            return _string;
        }
 
        return "";
    }

    function fund() external payable {}

    function onReceivedMessage(address sender, string memory eventIndex, bytes memory data) internal view override {
        if(isChannelAvailable(sender) &&  compareIndex(eventIndex, "purchaseMade")){
            (address receiver, uint256 ammount) = abi.decode(data, (address, uint256));

            revert TransferError(receiver, ammount);
        }
    }
}