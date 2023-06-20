// SPDX-License-Identifier: MIT

/*
'####:'########::'####::'######::                   
. ##:: ##.... ##:. ##::'##... ##:                   
: ##:: ##:::: ##:: ##:: ##:::..::                   
: ##:: ########::: ##::. ######::                   
: ##:: ##.. ##:::: ##:::..... ##:                   
: ##:: ##::. ##::: ##::'##::: ##:                   
'####: ##:::. ##:'####:. ######::                   
....::..:::::..::....:::......:::                   
'########::'########::'########::'######::'##:::::::
 ##.... ##: ##.... ##:... ##..::'##... ##: ##:::::::
 ##:::: ##: ##:::: ##:::: ##:::: ##:::..:: ##:::::::
 ########:: ########::::: ##:::: ##::::::: ##:::::::
 ##.....::: ##.. ##:::::: ##:::: ##::::::: ##:::::::
 ##:::::::: ##::. ##::::: ##:::: ##::: ##: ##:::::::
 ##:::::::: ##:::. ##:::: ##::::. ######:: ########:
..:::::::::..:::::..:::::..::::::......:::........:: 
 */

/// @title Iris Protocol
/// @notice Iris is a protocol that allows you to create a channel between two contracts
/// @author aurelianoa.eth | @aurealarcon | Copilot (Github) `Thanks bro`
/// @dev This contract is the main contract of the Iris protocol

pragma solidity ^0.8.17;
import { Listener } from "@aurelianoa/iris-channels/contracts/listener/Listener.sol";
import { IListener } from "@aurelianoa/iris-channels/contracts/listener/IListener.sol";
import { IEmitter } from "@aurelianoa/iris-channels/contracts/emitter/IEmitter.sol";
import { IChannel } from "@aurelianoa/iris-channels/contracts/channel/IChannel.sol";

import { Authorized } from "@privylabs/authorized/contracts/Authorized.sol";

///document all the functions

contract Iris is IChannel, Authorized {

    struct ChannelStruct {
        address[] listeners;
        bool active;
        bool lazy;
    }

    /// Storage
    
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
    function setChannelStatus(address emitter, bool active) external emitterSupport(emitter) onlyAuthorizedOperator {
       
        channel[emitter].active = active;
    }

    /// Set Channel Lazy Status
    /// @param emitter the emmiter contract address
    /// @param lazy the channel lazy status
    function setChannelLazyStatus(address emitter, bool lazy) external emitterSupport(emitter) onlyAuthorizedOperator {
       
        channel[emitter].lazy = lazy;
    }
    
    /// Set Channel Listener
    /// @param emitter the emmiter contract address
    /// @param listener the listener contract address
    function setListener(address emitter, address listener) external listenerSupport(listener) channelActive(emitter) onlyAuthorizedOperator {
        
        bool found = isInArray(channel[emitter].listeners, listener);
    
        if(!found) {
            channel[emitter].listeners.push(listener);
        }
    }

    /// Remove channel listener
    /// @param emitter the emmiter contract address
    /// @param listener the listener contract address
    function removeChannelListener(address emitter, address listener) external onlyAuthorizedOperator {
        address[] memory _listeners = channel[emitter].listeners;
        uint256 index = findInArray(_listeners, listener);
        
        require(index < _listeners.length, "Listener not found");

        removeFromArray(emitter, index);
    }

    /// Set channel info
    /// @param emitter the emmiter contract address
    /// @param listeners the listeners contract addresses
    function setChannel(address emitter, address[] memory listeners) external emitterSupport(emitter) onlyAuthorizedOperator {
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
    
    /// Broadcast a Message
    /// @param eventIndex the event index
    /// @param data the data to be broadcasted
    /// @dev the data object could be an empty string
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
    
    /// Get Channel listeners
    /// @param emitter the emmiter contract address
    /// @return array listeners contract addresses
    function getListeners(address emitter) public view returns (address [] memory) {
        return channel[emitter].listeners;
    }

    /// Find in array
    /// @param addresses the array of addresses
    /// @param lookUp the address to look up
    /// @return the index of the address in the array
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

    /// Is in Array
    /// @param addresses the array of addresses
    /// @param lookUp the address to look up
    /// @return true if the address is in the array
    function isInArray(address[] memory addresses, address lookUp) internal pure returns (bool) {
        return findInArray(addresses, lookUp) < addresses.length;
    }

    /// Remove from array
    /// @param emitter the emmiter contract address
    /// @param index the index of the address to be removed
    function removeFromArray(address emitter, uint256 index) internal {
        if(index > channel[emitter].listeners.length) return;

        channel[emitter].listeners[index] = channel[emitter].listeners[channel[emitter].listeners.length - 1];
        channel[emitter].listeners.pop();
    }

}