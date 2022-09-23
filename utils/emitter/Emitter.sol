// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;
import "./IEmitter.sol";
import "../channel/IChannel.sol";
import "@openzeppelin/contracts/utils/introspection/ERC165.sol";

abstract contract Emitter is IEmitter, ERC165 {

    function broadcast(address _channel, string memory eventIndex) public {
        require(_channel != address(0), "not supported channel");
        IChannel channel = IChannel(_channel);
        channel.broadcast(eventIndex);
    }

    function broadcast(address _channel, string memory eventIndex, string memory message) public {
        require(_channel != address(0), "not supported channel");
        IChannel channel = IChannel(_channel);
        channel.broadcast(eventIndex, message);
    }

    function broadcast(address _channel, string memory eventIndex, bytes memory data) public {
        require(_channel != address(0), "not supported channel");
        IChannel channel = IChannel(_channel);
        channel.broadcast(eventIndex, data);
    }

    function broadcast(address _channel, string memory eventIndex, bytes memory data, string memory message) public {
        require(_channel != address(0), "not supported channel");
        IChannel channel = IChannel(_channel);
        channel.broadcast(eventIndex, data, message);
    }

    /**
     * @dev See {IERC165-supportsInterface}.
     */
    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC165, IERC165) returns (bool) {
        return interfaceId == type(IEmitter).interfaceId || super.supportsInterface(interfaceId);
    }
}