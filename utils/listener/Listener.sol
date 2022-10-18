// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;
import "./IListener.sol";
import "@openzeppelin/contracts/utils/introspection/ERC165.sol";

abstract contract Listener is IListener, ERC165 {

    struct Message {
        string eventIndex;
        string message;
        bytes data;
    }
    
    mapping(address => Message) internal lastMessages;

    function listen(address sender, string memory eventIndex) virtual public {
        Message memory _message = Message(eventIndex, "", "");
        lastMessages[sender] = _message;
        onReceivedMessage(sender, eventIndex);
    }

    function listen(address sender, string memory eventIndex, string memory message) virtual public {
        Message memory _message = Message(eventIndex, message, "");
        lastMessages[sender] = _message;
        onReceivedMessage(sender, eventIndex);
    }

    function listen(address sender, string memory eventIndex, bytes memory data) virtual public {
        Message memory _message = Message(eventIndex, "", data);
        lastMessages[sender] = _message;
        onReceivedMessage(sender, eventIndex);
    }

    function listen(address sender, string memory eventIndex, bytes memory data, string memory message) virtual public {
        Message memory _message = Message(eventIndex, message, data);
        lastMessages[sender] = _message;
        onReceivedMessage(sender, eventIndex);
    }

    function onReceivedMessage(address sender, string memory eventIndex) virtual internal {}
    
    function compareIndex(string memory a, string memory b) public pure returns (bool) {
        return (keccak256(abi.encodePacked((a))) == keccak256(abi.encodePacked((b))));
    }

    /**
     * @dev See {IERC165-supportsInterface}.
     */
    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC165, IERC165) returns (bool) {
        return interfaceId == type(IListener).interfaceId || super.supportsInterface(interfaceId);
    }
}

