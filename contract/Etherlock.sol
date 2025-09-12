// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title EtherLock
 * @dev A smart contract that locks Ether for a specified duration
 */
contract EtherLock {
    struct Lock {
        uint256 amount;
        uint256 unlockTime;
        address beneficiary;
        bool withdrawn;
    }
    
    mapping(uint256 => Lock) public locks;
    mapping(address => uint256[]) public userLocks;
    uint256 public nextLockId;
    
    event EtherLocked(
        uint256 indexed lockId,
        address indexed locker,
        address indexed beneficiary,
        uint256 amount,
        uint256 unlockTime
    );
    
    event EtherWithdrawn(
        uint256 indexed lockId,
        address indexed beneficiary,
        uint256 amount
    );
    
    /**
     * @dev Lock Ether for a specified duration
     * @param _duration Duration in seconds to lock the Ether
     * @param _beneficiary Address that can withdraw the locked Ether
     */
    function lockEther(uint256 _duration, address _beneficiary) 
        external 
        payable 
        returns (uint256) 
    {
        require(msg.value > 0, "Must send Ether to lock");
        require(_duration > 0, "Duration must be greater than 0");
        require(_beneficiary != address(0), "Invalid beneficiary address");
        
        uint256 unlockTime = block.timestamp + _duration;
        uint256 lockId = nextLockId++;
        
        locks[lockId] = Lock({
            amount: msg.value,
            unlockTime: unlockTime,
            beneficiary: _beneficiary,
            withdrawn: false
        });
        
        userLocks[msg.sender].push(lockId);
        
        emit EtherLocked(lockId, msg.sender, _beneficiary, msg.value, unlockTime);
        
        return lockId;
    }
    
    /**
     * @dev Withdraw locked Ether after the unlock time
     * @param _lockId ID of the lock to withdraw from
     */
    function withdrawEther(uint256 _lockId) external {
        Lock storage lock = locks[_lockId];
        
        require(lock.amount > 0, "Lock does not exist");
        require(!lock.withdrawn, "Ether already withdrawn");
        require(msg.sender == lock.beneficiary, "Only beneficiary can withdraw");
        require(block.timestamp >= lock.unlockTime, "Ether is still locked");
        
        lock.withdrawn = true;
        uint256 amount = lock.amount;
        
        (bool success, ) = payable(lock.beneficiary).call{value: amount}("");
        require(success, "Transfer failed");
        
        emit EtherWithdrawn(_lockId, lock.beneficiary, amount);
    }
    
    /**
     * @dev Get lock details
     * @param _lockId ID of the lock
     */
    function getLock(uint256 _lockId) 
        external 
        view 
        returns (
            uint256 amount,
            uint256 unlockTime,
            address beneficiary,
            bool withdrawn,
            bool canWithdraw
        ) 
    {
        Lock memory lock = locks[_lockId];
        return (
            lock.amount,
            lock.unlockTime,
            lock.beneficiary,
            lock.withdrawn,
            block.timestamp >= lock.unlockTime && !lock.withdrawn
        );
    }
    
    /**
     * @dev Get all lock IDs for a user
     * @param _user Address of the user
     */
    function getUserLocks(address _user) 
        external 
        view 
        returns (uint256[] memory) 
    {
        return userLocks[_user];
    }
    
    /**
     * @dev Check how much time is left before a lock can be withdrawn
     * @param _lockId ID of the lock
     */
    function getTimeLeft(uint256 _lockId) 
        external 
        view 
        returns (uint256) 
    {
        Lock memory lock = locks[_lockId];
        if (block.timestamp >= lock.unlockTime) {
            return 0;
        }
        return lock.unlockTime - block.timestamp;
    }
    
    /**
     * @dev Emergency function to extend lock time (only beneficiary)
     * @param _lockId ID of the lock
     * @param _additionalTime Additional time in seconds
     */
    function extendLock(uint256 _lockId, uint256 _additionalTime) external {
        Lock storage lock = locks[_lockId];
        
        require(lock.amount > 0, "Lock does not exist");
        require(!lock.withdrawn, "Lock already withdrawn");
        require(msg.sender == lock.beneficiary, "Only beneficiary can extend");
        require(_additionalTime > 0, "Additional time must be greater than 0");
        
        lock.unlockTime += _additionalTime;
        
        emit EtherLocked(_lockId, msg.sender, lock.beneficiary, lock.amount, lock.unlockTime);
    }
}
