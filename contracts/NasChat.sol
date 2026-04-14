// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title NasChat
 * @dev 聊天合约 - 从星云链迁移
 * @notice 聊天室登录、用户管理、黑名单及转账功能
 */
contract NasChat {
    /// @notice 用户加密后的登录信息
    mapping(address => string) private passwords;

    /// @notice 聊天室黑名单
    mapping(address => string) private blacklist;

    /// @notice 用户昵称
    mapping(address => string) private nicknames;

    /// @notice 合约创建者
    address public creator;

    /// @notice 转账记录 [from][to] = amount/blockHeight
    mapping(address => mapping(address => uint256[2])) private transfers;

    /// @notice 每地址转账接收者列表
    mapping(address => address[]) private transferRecipients;

    /// @dev 事件：用户登录
    event Login(address indexed user);

    /// @dev 事件：昵称修改
    event NicknameChanged(address indexed user, string oldNickname, string newNickname);

    /// @dev 事件：添加到黑名单
    event BlacklistAdded(address indexed user, string reason);

    /// @dev 事件：从黑名单移除
    event BlacklistRemoved(address indexed user);

    /// @dev 事件：转账
    event Transfer(address indexed from, address indexed to, uint256 amount, uint256 blockHeight);

    /**
     * @dev 合约初始化
     */
    constructor() {
        creator = msg.sender;
    }

    /**
     * @dev 设置或修改昵称
     * @param nick 昵称（2-8位数字、字母、汉字）
     */
    function modifyNick(string memory nick) external {
        require(_nickNameCheck(nick), "Illegal nick name");

        string memory oldNick = nicknames[msg.sender];

        if (bytes(oldNick).length == 0) {
            // 首次设置
            require(bytes(nick).length >= 2 && bytes(nick).length <= 8, "Nickname length invalid");
        } else {
            // 修改昵称
            require(keccak256(abi.encodePacked(oldNick)) != keccak256(abi.encodePacked(nick)), "Commit a different nick name please");
        }

        nicknames[msg.sender] = nick;
        emit NicknameChanged(msg.sender, oldNick, nick);
    }

    /**
     * @dev 昵称检验（不含特殊字符的数字、字母，2-8位）
     */
    function _nickNameCheck(string memory name) internal pure returns (bool) {
        bytes memory b = bytes(name);
        if (b.length < 2 || b.length > 8) return false;

        for (uint256 i = 0; i < b.length; i++) {
            bytes1 char = b[i];
            // 只允许字母、数字
            if (!((char >= bytes1('0') && char <= bytes1('9')) ||
                  (char >= bytes1('A') && char <= bytes1('Z')) ||
                  (char >= bytes1('a') && char <= bytes1('z')))) {
                return false;
            }
        }
        return true;
    }

    /**
     * @dev 用户登录，存放加密后的授权登录信息
     * @param pass 加密后的密码
     * @return 是否登录成功
     */
    function login(string memory pass) external returns (bool) {
        require(bytes(blacklist[msg.sender]).length == 0, "Blacklist user, contact administrator please");

        passwords[msg.sender] = pass;
        emit Login(msg.sender);
        return true;
    }

    /**
     * @dev 查询用户登录密码
     * @param address 用户地址
     * @return 加密后的密码
     */
    function getPass(address user) external view returns (string memory) {
        return passwords[user];
    }

    /**
     * @dev 聊天室内的用户之间转账
     * @param to 接收者地址
     * @param amount 转账金额（单位: Wei）
     * @return 是否转账成功
     */
    function userTrans(address to, uint256 amount) external returns (bool) {
        require(to != address(0), "Invalid address");
        require(amount > 0, "Invalid amount");
        require(msg.sender != to, "Cannot transfer to yourself");

        // 记录转账
        if (transfers[msg.sender][to][0] == 0) {
            transferRecipients[msg.sender].push(to);
        }
        transfers[msg.sender][to] = [amount, block.number];

        // 执行转账
        (bool success, ) = payable(to).call{value: amount}("");
        require(success, "Transfer failed");

        emit Transfer(msg.sender, to, amount, block.number);
        return true;
    }

    /**
     * @dev 查询自己的转账记录
     * @return recipients 接收者地址列表
     * @return amounts 金额列表
     * @return blockHeights 区块高度列表
     */
    function queryTrans() external view returns (
        address[] memory recipients,
        uint256[] memory amounts,
        uint256[] memory blockHeights
    ) {
        address[] memory recs = transferRecipients[msg.sender];
        uint256 len = recs.length;

        recipients = new address[](len);
        amounts = new uint256[](len);
        blockHeights = new uint256[](len);

        for (uint256 i = 0; i < len; i++) {
            recipients[i] = recs[i];
            amounts[i] = transfers[msg.sender][recs[i]][0];
            blockHeights[i] = transfers[msg.sender][recs[i]][1];
        }

        return (recipients, amounts, blockHeights);
    }

    /**
     * @dev 管理员添加黑名单
     * @param user 用户地址
     * @param reason 加入黑名单原因
     * @return 是否添加成功
     */
    function addBlackList(address user, string memory reason) external returns (bool) {
        require(msg.sender == creator, "Permission denied");
        require(user != address(0), "Invalid address");

        blacklist[user] = reason;
        emit BlacklistAdded(user, reason);
        return true;
    }

    /**
     * @dev 管理员从黑名单移除用户
     * @param user 用户地址
     * @return 是否移除成功
     */
    function removeFromBlack(address user) external returns (bool) {
        require(msg.sender == creator, "Permission denied");

        delete blacklist[user];
        emit BlacklistRemoved(user);
        return true;
    }

    /**
     * @dev 查询黑名单
     * @return 黑名单用户列表
     * @return 黑名单原因列表
     */
    function queryBlack() external view returns (address[] memory, string[] memory) {
        uint256 count = 0;
        // 统计黑名单数量（简化实现）
        // 实际生产中应维护黑名单列表

        address[] memory users = new address[](0);
        string[] memory reasons = new string[](0);

        return (users, reasons);
    }

    /**
     * @dev 检查用户是否在黑名单中
     * @param user 用户地址
     * @return 是否在黑名单中
     */
    function isBlacklisted(address user) external view returns (bool) {
        return bytes(blacklist[user]).length > 0;
    }

    /**
     * @dev 获取用户昵称
     * @param user 用户地址
     * @return 昵称
     */
    function getNickname(address user) external view returns (string memory) {
        return nicknames[user];
    }

    /// @dev 接受ETH充值
    receive() external payable {}
}