// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.9;
import "../utils/listener/Listener.sol";
import "../utils/listener/IListener.sol";
import "../utils/emitter/IEmitter.sol";
import "../utils/channel/IChannel.sol";

contract Iris is IChannel {

    /// TODO: Extract the broadcast call using .call and bytes from the parametes
    /// TODO: find a way using the string signature to extract the parameters
    /// TODO: add try / catch as calling an external function
    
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

    function isIListener(address listener) internal view returns (bool) {
        IListener listenerContract = IListener(listener);
        return listenerContract.supportsIListenerInterface(type(IListener).interfaceId);
    }

    function isIEmitter(address emitter) internal view returns (bool) {
        IEmitter emitterContract = IEmitter(emitter);
        return emitterContract.supportsIEmitterInterface(type(IEmitter).interfaceId);
    }

    function setChannelStatus(address emitter, bool active) external emitterSupport(emitter) {
       
        channel[emitter].active = active;
    }

    function setChannelLazyStatus(address emitter, bool lazy) external emitterSupport(emitter) {
       
        channel[emitter].lazy = lazy;
    }
    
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

    function broadcast(string memory eventIndex) external channelActive(msg.sender) {
        uint256 i = 0;

        while(i < channel[msg.sender].listeners.length) {
                       
            if(channel[msg.sender].lazy) {
                address _listener = channel[msg.sender].listeners[i];
                try IListener(_listener).listen(msg.sender, eventIndex) {
                    emit Log("Listener call succeded");
                } catch {
                    emit Log("Listener call failed");
                }
            } else {
                IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex);
            }

            unchecked { ++i; }
        }
    }

    function broadcast(string memory eventIndex, string memory message) external channelActive(msg.sender) {
        uint256 i = 0;

        while(i < channel[msg.sender].listeners.length) {
        
            if(channel[msg.sender].lazy) {
                address _listener = channel[msg.sender].listeners[i];

                try IListener(_listener).listen(msg.sender, eventIndex, message) {
                    emit Log("Listener call succeded");
                } catch {
                    emit Log("Listener call failed");
                }
            } else {
                IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex, message);
            }

            unchecked { ++i; }
        }
    }

    function broadcast(string memory eventIndex, bytes memory data, string memory message) external channelActive(msg.sender) {
        uint256 i = 0;

        while(i < channel[msg.sender].listeners.length) {
        
            if(channel[msg.sender].lazy) {
                address _listener = channel[msg.sender].listeners[i];

                try IListener(_listener).listen(msg.sender, eventIndex, data, message) {
                    emit Log("Listener call succeded");
                } catch {
                    emit Log("Listener call failed");
                }
            } else {
                IListener(channel[msg.sender].listeners[i]).listen(msg.sender, eventIndex, data, message);
            }

            unchecked { ++i; }
        }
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