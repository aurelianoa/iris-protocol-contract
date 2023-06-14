// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;
import "../utils/listener/Listener.sol";
import "../utils/listener/IListener.sol";
import "../utils/emitter/IEmitter.sol";
import "../utils/channel/IChannel.sol";

///document all the functions

contract Iris is IChannel {

    struct ChannelStruct {
        address[] listeners;
        bool active;
        bool lazy;
    }
    
    mapping (address => ChannelStruct) private channel;

    /// Events

    event Log(string message);
    event LogBytes(bytes data);

    /// Errors

    error NoIListener(address listener);
    error NoIEmitter(address emitter);
    error ChannelNotActive();

    /// Modifiers

    modifier listenerSupport(address listener) {
        if(!isIListener(listener)) revert NoIListener(listener);
        
        _;
    }

    modifier emitterSupport(address emitter) {
        if(!isIEmitter(emitter)) revert NoIEmitter(emitter);

        _;
    }

    modifier channelActive(address emitter) {
        if(!channel[emitter].active) revert ChannelNotActive();

        _;
    }

    /// Check if the contract supports the IListener interface
    /// @param listener The address of the listener contract
    /// @return true if the contract supports the IListener interface
    function isIListener(address listener) internal view returns (bool) {
        IListener listenerContract = IListener(listener);
        return listenerContract.supportsIListenerInterface(type(IListener).interfaceId);
    }

    /// Check if the contract supports the IEmitter interface
    /// @param emitter The address of the emitter contract
    /// @return true if the contract supports the IEmitter interface
    function isIEmitter(address emitter) internal view returns (bool) {
        IEmitter emitterContract = IEmitter(emitter);
        return emitterContract.supportsIEmitterInterface(type(IEmitter).interfaceId);
    }

    /// Set Channel Status
    /// @param emitter the emmiter contract address
    /// @param active the channel status
    function setChannelStatus(address emitter, bool active) external emitterSupport(emitter) {
       
        channel[emitter].active = active;
    }

    /// Set Channel Lazy Status
    /// @param emitter the emmiter contract address
    /// @param lazy the channel lazy status
    function setChannelLazyStatus(address emitter, bool lazy) external emitterSupport(emitter) {
       
        channel[emitter].lazy = lazy;
    }
    
    /// Set Channel Listener
    /// @param emitter the emmiter contract address
    /// @param listener the listener contract address
    function setListener(address emitter, address listener) external listenerSupport(listener) channelActive(emitter) {
        
        bool found = isInArray(channel[emitter].listeners, listener);
    
        if(!found) {
            channel[emitter].listeners.push(listener);
        }
    }

    function removeChannelListener(address emitter, address listener) external {
        address[] memory _listeners = channel[emitter].listeners;
        uint256 index = findInArray(_listeners, listener);
        
        require(index < _listeners.length, "Listener not found");

        removeFromArray(emitter, index);
    }

    function setChannel(address emitter, address[] memory listeners) external emitterSupport(emitter) {
        require(listeners.length > 0, "Listeners must not be empty");

        uint256 i = 0;
        do {
            address _listener = listeners[i];
            
            if(!isIListener(_listener)) revert NoIListener(_listener);

            bool found = isInArray(channel[emitter].listeners, _listener);
            if(!found) {
                channel[emitter].listeners.push(_listener);
            }
            unchecked { ++i; }
        } while(i < listeners.length);

        /// @dev initial status, Channel will be closed for security reasons
        channel[emitter].active = false;
        channel[emitter].lazy = false;
    }

    function broadcast(string memory eventIndex, bytes memory data) external channelActive(msg.sender) {
        uint256 i = 0;

        while(i < channel[msg.sender].listeners.length) {
        
            if(channel[msg.sender].lazy) {
                address _listener = channel[msg.sender].listeners[i];

                try IListener(_listener).listen(msg.sender, eventIndex, data) {
                    emit Log("Listener call succeded");
                } catch {
                    emit Log("Listener call failed");
                }
            } else {
                IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex, data);
            }

            unchecked { ++i; }
        }
    }
    
    function getListeners(address emitter) public view returns (address [] memory) {
        return channel[emitter].listeners;
    }

    function findInArray(address[] memory addresses, address lookUp) internal pure returns(uint256) {
        uint256 i = 0;
        
        uint256 found_index = addresses.length; /// @notice set up out of bounds

        while (i < addresses.length) {
            if(addresses[i] == lookUp) {
                found_index = i;
                break;
            }
            unchecked { ++i; }
        }

        return found_index;
    }

    function isInArray(address[] memory addresses, address lookUp) internal pure returns (bool) {
        return findInArray(addresses, lookUp) < addresses.length;
    }

    function removeFromArray(address emitter, uint256 index) internal {
        if(index > channel[emitter].listeners.length) return;

        channel[emitter].listeners[index] = channel[emitter].listeners[channel[emitter].listeners.length - 1];
        channel[emitter].listeners.pop();
    }

}