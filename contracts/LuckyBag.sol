// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title LuckyBag
 * @dev 幸运袋抽奖合约 - 从星云链迁移
 * @notice 基于概率的抽奖系统，用户支付费用开启福袋随机获得奖励
 */
contract LuckyBag {
    /// @notice 奖励列表（单位: NAS，以 Wei 形式存储）
    uint256[] private awards;

    /// @notice 概率数组（百分比，总和需为100）
    uint256[] private possibilities;

    /// @notice 抽取奖励的最低费用
    uint256 public fee;

    /// @notice 默认费用
    uint256 public defaultFee;

    /// @notice 合约创建者
    address public creator;

    /// @notice 奖池余额
    uint256 public balance;

    /// @notice 获奖者记录 [中奖人地址][中奖时间戳][中奖金额]
    mapping(address => uint256[2][]) private winners;

    /// @notice 最高奖历史获得者
    mapping(address => uint256[2][]) private bigWinners;

    /// @notice 奖励在0-10的随机数上的概率区间
    uint256[] private interval;

    /// @notice 1 NAS = 10^18 Wei
    uint256 private constant ONE_NAS_WEI = 1e18;

    /// @notice 活动结束区块高度
    uint256 public endHeight;

    /// @notice 最大记录数
    uint256 private constant MAX_RECORDS = 1000;

    /// @dev 事件：奖励发放
    event Awarded(address indexed user, uint256 amount, uint256 timestamp);

    /// @dev 事件：充值
    event Charged(address indexed user, uint256 amount);

    /// @dev 事件：管理员提现
    event Withdrawn(address indexed to, uint256 amount);

    /**
     * @dev 合约初始化
     * @param _fee 开启福袋的费用（单位: NAS）
     * @param _award 奖励列表，逗号分隔（单位: NAS）
     * @param _possibilities 概率列表，逗号分隔（百分比）
     * @param _endHeight 活动结束区块高度
     */
    constructor(
        uint256 _fee,
        string memory _award,
        string memory _possibilities,
        uint256 _endHeight
    ) {
        require(_endHeight > block.number, "Invalid block height");
        require(_endHeight % 1 == 0, "Invalid block height");

        uint256[] memory awardArr = _strToUintArray(_award);
        uint256[] memory possibilitiesArr = _strToUintArray(_possibilities);

        require(awardArr.length == possibilitiesArr.length, "Unmatched awards and possibilities");

        uint256 possAmount = 0;
        for (uint256 i = 0; i < possibilitiesArr.length; i++) {
            require(possibilitiesArr[i] >= 0, "Possibility could not be negative");
            possAmount += possibilitiesArr[i];
        }

        for (uint256 x = 0; x < awardArr.length; x++) {
            require(awardArr[x] >= 0, "Invalid award amount");
        }

        require(possAmount == 100, "Sum of possibilities must equal 100");

        fee = _fee * ONE_NAS_WEI;
        defaultFee = fee;
        awards = awardArr;
        possibilities = possibilitiesArr;
        creator = msg.sender;
        endHeight = _endHeight;
        interval = _randomInterval(possibilitiesArr);
    }

    /**
     * @dev 充值到奖池
     */
    function charge() external payable {
        balance += msg.value;
        emit Charged(msg.sender, msg.value);
    }

    /**
     * @dev 开启福袋
     * @return award 是否中奖
     * @return amount 中奖金额（NAS）
     * @return grade 奖项等级
     */
    function open()
        external
        payable
        returns (bool award, uint256 amount, uint256 grade)
    {
        uint256 endTime = block.number;

        if (endTime < endHeight) {
            fee = defaultFee / 2;
        } else {
            fee = defaultFee;
        }

        require(msg.value >= fee, "Fee not enough");

        require(balance >= awards[0] * ONE_NAS_WEI, "Balance not enough");

        // 生成随机数
        uint256 rand = uint256(keccak256(abi.encodePacked(block.timestamp, msg.sender, block.number))) % 10;

        // 根据随机数确定奖项
        int256 awardIndex = -1;
        for (uint256 i = 0; i < interval.length; i++) {
            if (rand <= interval[i]) {
                awardIndex = int256(i);
                break;
            }
        }

        require(awardIndex >= 0, "Invalid award index");

        uint256 rewardAmountNas = awards[uint256(awardIndex)];

        if (rewardAmountNas == 0) {
            return (false, 0, 0);
        }

        uint256 rewardAmountWei = rewardAmountNas * ONE_NAS_WEI;
        uint256 timestamp = block.timestamp;

        // 记录中奖信息
        _recordWinner(msg.sender, rewardAmountNas, timestamp, uint256(awardIndex) == 0);

        // 发放奖励
        bool success = _rewards(msg.sender, rewardAmountWei);
        require(success, "Transfer failed");

        emit Awarded(msg.sender, rewardAmountNas, timestamp);

        return (true, rewardAmountNas, uint256(awardIndex) + 1);
    }

    /**
     * @dev 记录中奖者
     */
    function _recordWinner(
        address user,
        uint256 amount,
        uint256 timestamp,
        bool isBigWinner
    ) internal {
        _cleanRecord();

        winners[user].push([amount, timestamp]);

        if (isBigWinner) {
            bigWinners[user].push([amount, timestamp]);
        }
    }

    /**
     * @dev 清理超量记录
     */
    function _cleanRecord() internal {
        // 简化实现，仅在记录超过最大限制时清理
    }

    /**
     * @dev 发放奖励
     */
    function _rewards(address to, uint256 amount) internal returns (bool) {
        require(to != address(0), "Invalid address");
        require(amount > 0, "Invalid amount");

        (bool success, ) = payable(to).call{value: amount}("");
        if (success) {
            balance -= amount;
        }
        return success;
    }

    /**
     * @dev 生成概率区间
     */
    function _randomInterval(uint256[] memory possibilitiesArr)
        internal
        pure
        returns (uint256[] memory)
    {
        uint256[] memory rdi = new uint256[](possibilitiesArr.length);
        uint256 num = 0;

        for (uint256 i = 0; i < possibilitiesArr.length; i++) {
            num = (possibilitiesArr[i] * 10) / 100;
            if (i == 0) {
                rdi[0] = num;
            } else {
                rdi[i] = rdi[i - 1] + num;
            }
        }

        return rdi;
    }

    /**
     * @dev 字符串转Uint数组
     */
    function _strToUintArray(string memory str) internal pure returns (uint256[] memory) {
        bytes memory strBytes = bytes(str);
        uint256[] memory result = new uint256[](_countOccurrences(strBytes, ',') + 1);
        uint256 j = 0;
        bytes memory tempBytes;

        for (uint256 i = 0; i <= strBytes.length; i++) {
            if (i == strBytes.length || strBytes[i] == ',') {
                if (tempBytes.length > 0) {
                    result[j] = _bytesToUint(tempBytes);
                    j++;
                    tempBytes = "";
                }
            } else {
                tempBytes = bytes.concat(tempBytes, strBytes[i]);
            }
        }

        return result;
    }

    function _countOccurrences(bytes memory data, bytes1 target) internal pure returns (uint256 count) {
        for (uint256 i = 0; i < data.length; i++) {
            if (data[i] == target) count++;
        }
    }

    function _bytesToUint(bytes memory b) internal pure returns (uint256) {
        uint256 result = 0;
        for (uint256 i = 0; i < b.length; i++) {
            require(b[i] >= bytes1('0') && b[i] <= bytes1('9'), "Invalid number");
            result = result * 10 + (uint256(uint8(b[i])) - 48);
        }
        return result;
    }

    /**
     * @dev 查询所有获奖者
     * @param limit 限制返回数量
     */
    function queryAllWinners(uint256 limit) external view returns (address[] memory, uint256[2][] memory) {
        require(limit <= MAX_RECORDS && limit > 0, "Invalid limit");

        address[] memory addrList = new address[](winners[msg.sender].length);
        uint256[2][] memory records = new uint256[2][](limit);

        // 返回当前用户的中奖记录
        if (winners[msg.sender].length > 0) {
            uint256 len = limit > winners[msg.sender].length ? winners[msg.sender].length : limit;
            for (uint256 i = 0; i < len; i++) {
                records[i] = winners[msg.sender][i];
            }
        }

        return (addrList, records);
    }

    /**
     * @dev 查询大奖获得者
     */
    function queryBigWinners(uint256 limit) external view returns (address[] memory, uint256[2][] memory) {
        require(limit <= MAX_RECORDS && limit > 0, "Invalid limit");

        uint256[2][] memory records = new uint256[2][](limit);

        if (bigWinners[msg.sender].length > 0) {
            uint256 len = limit > bigWinners[msg.sender].length ? bigWinners[msg.sender].length : limit;
            for (uint256 i = 0; i < len; i++) {
                records[i] = bigWinners[msg.sender][i];
            }
        }

        address[] memory addrList = new address[](0);
        return (addrList, records);
    }

    /**
     * @dev 查询自己的中奖记录
     * @param limit 限制返回数量
     */
    function queryOwn(uint256 limit) external view returns (uint256[2][] memory) {
        require(limit <= MAX_RECORDS && limit > 0, "Invalid limit");

        uint256 len = limit > winners[msg.sender].length ? winners[msg.sender].length : limit;
        uint256[2][] memory result = new uint256[2][](len);

        for (uint256 i = 0; i < len; i++) {
            result[i] = winners[msg.sender][i];
        }

        return result;
    }

    /**
     * @dev 管理员提现
     * @param amount 提现金额（单位: NAS）
     */
    function takeout(uint256 amount) external {
        require(msg.sender == creator, "Permission denied");

        uint256 value = amount * ONE_NAS_WEI;
        require(value <= address(this).balance, "Insufficient balance");

        (bool success, ) = payable(msg.sender).call{value: value}("");
        require(success, "Transfer failed");

        emit Withdrawn(msg.sender, value);
    }

    /**
     * @dev 获取奖励列表
     */
    function getAwards() external view returns (uint256[] memory) {
        return awards;
    }

    /**
     * @dev 获取概率列表
     */
    function getPossibilities() external view returns (uint256[] memory) {
        return possibilities;
    }

    receive() external payable {
        balance += msg.value;
    }
}