// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;
import "../utils/listener/Listener.sol";
import "../utils/listener/IListener.sol";
import "../utils/emitter/IEmitter.sol";
import "../utils/channel/IChannel.sol";

contract Iris is IChannel {

    //TODO: Remove listener
    
    struct ChannelStruct {
        address[] listeners;
        bool active;
    }
    
    mapping (address => ChannelStruct) private channel;

    function setChannelStatus(address emitter, bool active) external {
        IEmitter emitterContract = IEmitter(emitter);
        require(emitterContract.supportsInterface(type(IEmitter).interfaceId), "no IListener support");

        channel[emitter].active = active;
    }
    
    function setListener(address emitter, address listener) external {
        require(channel[emitter].active, "Emitter no active");
        IListener listenerContract = IListener(listener);
        require(listenerContract.supportsInterface(type(IListener).interfaceId), "no IListener support");

        (bool found, uint256 found_index) = findInArray(channel[emitter].listeners, listener);
    
        if(!found) {
                channel[emitter].listeners.push(listener);
        }
    }

    function removeChannelListener(address emitter, address listener)  external {
        (bool found, uint256 index) = findInArray(channel[emitter].listeners, listener);
        
        require(found, "Listener not found");

        removeFromArray(emitter, index);
    }

    function setChannel(address emitter, address[] memory listeners) external {
        require(listeners.length > 0, "Listeners must not be empty");

        IEmitter emitterContract = IEmitter(emitter);
        require(emitterContract.supportsInterface(type(IEmitter).interfaceId), "no IEmitter support");

        uint256 i = 0;
        do {
            address _listener = listeners[i];
            IListener listenerContract = IListener(_listener);
            require(listenerContract.supportsInterface(type(IListener).interfaceId), "no IListener support");

            (bool found, uint256 found_index) = findInArray(channel[emitter].listeners, _listener);
            if(!found) {
                channel[emitter].listeners.push(_listener);
            }
            unchecked { ++i; }
        } while(i < listeners.length);

        channel[emitter].active = true;
    }

    function broadcast(string memory eventIndex) external {
        require(channel[msg.sender].active, "Channel no active");

        uint256 i = 0;
        do {
            IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex);
            unchecked { ++i; }
        } while(i < channel[msg.sender].listeners.length);
    }

    function broadcast(string memory eventIndex, string memory message) external {
        require(channel[msg.sender].active, "Channel no active");

        uint256 i = 0;
        do {
            IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex, message);
            unchecked { ++i; }
        } while(i < channel[msg.sender].listeners.length);
    }

    function broadcast(string memory eventIndex, bytes memory data, string memory message) external {
        require(channel[msg.sender].active, "Channel no active");

        uint256 i = 0;
        do {
            IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex, data, message);
            unchecked { ++i; }
        } while(i < channel[msg.sender].listeners.length);
    }

    function broadcast(string memory eventIndex, bytes memory data) external {
        require(channel[msg.sender].active, "Channel no active");

        uint256 i = 0;
        do {
            IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex, data);
            unchecked { ++i; }
        } while(i < channel[msg.sender].listeners.length);
    }

    function getListeners(address emitter) public view returns (address [] memory) {
        return channel[emitter].listeners;
    }

    function findInArray(address[] memory addresses, address lookUp) internal pure returns( bool, uint256 ) {
        uint256 i = 0;
        bool found = false;
        uint256 found_index = addresses.length; /// @notice set up out of bounds

        if(addresses.length <= 0) return (false, found_index);

        do {
            if(addresses[i] == lookUp) {
                found = true;
                found_index = i;
                break;
            }
            unchecked { ++i; }
        } while (i < addresses.length);

        return (found, found_index);
    }

    function removeFromArray(address emitter, uint256 index) internal {
        if(index > channel[emitter].listeners.length) return;

        channel[emitter].listeners[index] = channel[emitter].listeners[channel[emitter].listeners.length - 1];
        channel[emitter].listeners.pop();
    }

}