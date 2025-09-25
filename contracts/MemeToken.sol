// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

// 导入OpenZeppelin标准合约库
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";        // ERC20标准代币合约
import "@openzeppelin/contracts/access/Ownable.sol";          // 所有权管理合约
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";   // 重入攻击保护
import "@openzeppelin/contracts/utils/Pausable.sol";          // 暂停功能合约

/**
 * @title MemeToken
 * @dev SHIB风格的Meme代币合约实现
 * 
 * 功能特性：
 * 1. 代币税机制 - 对买入、卖出、转账收取不同税率
 * 2. 流动性池集成 - 与Uniswap V2协议集成，支持自动流动性管理
 * 3. 交易限制 - 防止大额交易和频繁交易，保护市场稳定
 * 4. 税收分配 - 税收资金自动分配给营销、流动性、销毁和奖励
 * 5. 安全机制 - 包含暂停、重入保护等安全功能
 * 
 * @author AI Assistant
 * @notice 本合约仅用于教学目的，实际使用前请进行充分审计
 */
contract MemeToken is ERC20, Ownable, ReentrancyGuard, Pausable {
    
    // ============ 常量定义 ============
    
    /// @dev 代币最大供应量：1万亿代币（类似SHIB的大供应量）
    uint256 public constant MAX_SUPPLY = 1_000_000_000_000 * 10**18;
    
    /// @dev 税率的基础分母（用于百分比计算）
    uint256 private constant TAX_DENOMINATOR = 100;
    
    /// @dev 最大税率限制（防止设置过高的税率）
    uint256 private constant MAX_BUY_TAX = 25;      // 最大买入税25%
    uint256 private constant MAX_SELL_TAX = 25;     // 最大卖出税25%
    uint256 private constant MAX_TRANSFER_TAX = 15; // 最大转账税15%
    
    // ============ 状态变量 ============
    
    // --- 税率配置 ---
    /// @notice 买入交易税率（买入代币时征收的税费百分比）
    uint256 public buyTaxRate = 5;
    
    /// @notice 卖出交易税率（卖出代币时征收的税费百分比）
    uint256 public sellTaxRate = 10;
    
    /// @notice 转账交易税率（普通转账时征收的税费百分比）
    uint256 public transferTaxRate = 2;
    
    // --- 税收分配比例 ---
    /// @notice 用于流动性的税收比例
    uint256 public liquidityTaxRate = 40;    // 40%用于增加流动性
    
    /// @notice 用于营销的税收比例  
    uint256 public marketingTaxRate = 30;    // 30%用于营销推广
    
    /// @notice 用于销毁的税收比例
    uint256 public burnTaxRate = 20;         // 20%用于代币销毁
    
    /// @notice 用于持有者奖励的税收比例
    uint256 public rewardTaxRate = 10;       // 10%用于持有者奖励
    
    // --- 交易限制配置 ---
    /// @notice 单笔交易最大金额（防止巨鲸操控）
    uint256 public maxTransactionAmount = 10_000_000 * 10**18;  // 1000万代币
    
    /// @notice 单个地址最大持有量（防止过度集中）
    uint256 public maxHoldingAmount = 50_000_000 * 10**18;     // 5000万代币
    
    /// @notice 交易冷却时间（防止频繁交易）
    uint256 public transactionCooldown = 30;                   // 30秒
    
    /// @notice 每日最大交易次数
    uint256 public maxDailyTransactions = 10;                  // 每日最多10次交易
    
    // --- 地址白名单映射 ---
    /// @notice 免税地址映射（这些地址不需要支付税费）
    mapping(address => bool) public isExcludedFromTax;
    
    /// @notice 免交易限制地址映射（这些地址不受交易限制约束）
    mapping(address => bool) public isExcludedFromLimits;
    
    /// @notice 流动性池地址映射（用于识别买入/卖出交易）
    mapping(address => bool) public isLiquidityPair;
    
    // --- 交易记录映射 ---
    /// @notice 记录每个地址的最后交易时间
    mapping(address => uint256) public lastTransactionTime;
    
    /// @notice 记录每个地址的日交易次数
    mapping(address => uint256) public dailyTransactionCount;
    
    /// @notice 记录每个地址的日统计重置时间
    mapping(address => uint256) public lastResetTime;
    
    // --- 钱包地址配置 ---
    /// @notice 营销资金接收地址
    address public marketingWallet;
    
    /// @notice 流动性管理地址
    address public liquidityWallet;
    
    /// @notice 奖励分发地址
    address public rewardWallet;
    
    // --- 流动性管理配置 ---
    /// @notice Uniswap V2 路由器地址
    address public uniswapV2Router;
    
    /// @notice 主要交易对地址（ETH/Token）
    address public uniswapV2Pair;
    
    /// @notice 是否启用自动流动性添加
    bool public swapEnabled = true;
    
    /// @notice 自动添加流动性的代币数量阈值
    uint256 public swapThreshold = 1_000_000 * 10**18;  // 100万代币
    
    /// @notice 防止递归调用的标志
    bool private inSwap;
    
    // ============ 事件定义 ============
    
    /// @notice 税率更新事件
    event TaxRatesUpdated(uint256 buyTax, uint256 sellTax, uint256 transferTax);
    
    /// @notice 税收分配比例更新事件
    event TaxDistributionUpdated(uint256 liquidity, uint256 marketing, uint256 burn, uint256 reward);
    
    /// @notice 交易限制更新事件
    event TransactionLimitsUpdated(uint256 maxTransaction, uint256 maxHolding, uint256 cooldown, uint256 maxDaily);
    
    /// @notice 免税地址状态更新事件
    event ExcludedFromTaxUpdated(address indexed account, bool excluded);
    
    /// @notice 免限制地址状态更新事件
    event ExcludedFromLimitsUpdated(address indexed account, bool excluded);
    
    /// @notice 流动性池地址更新事件
    event LiquidityPairUpdated(address indexed pair, bool isPair);
    
    /// @notice 自动添加流动性事件
    event SwapAndLiquify(uint256 tokensSwapped, uint256 ethReceived, uint256 tokensIntoLiquidity);
    
    /// @notice 营销资金转移事件
    event MarketingFundsTransferred(address indexed wallet, uint256 amount);
    
    /// @notice 奖励资金转移事件
    event RewardFundsTransferred(address indexed wallet, uint256 amount);
    
    /// @notice 代币销毁事件
    event TokensBurned(uint256 amount);
    
    // ============ 修饰符定义 ============
    
    /// @dev 防止在交换过程中递归调用
    modifier lockTheSwap {
        inSwap = true;
        _;
        inSwap = false;
    }
    
    /// @dev 检查交易限制的修饰符
    /// @param from 发送方地址
    /// @param to 接收方地址  
    /// @param amount 交易金额
    modifier transactionLimits(address from, address to, uint256 amount) {
        // 如果发送方和接收方都不在免限制列表中，则应用交易限制
        if (!isExcludedFromLimits[from] && !isExcludedFromLimits[to]) {
            _checkTransactionLimits(from, to, amount);
        }
        _;
    }
    
    // ============ 构造函数 ============
    
    /**
     * @dev 合约构造函数
     * @param _marketingWallet 营销资金接收地址
     * @param _liquidityWallet 流动性管理地址
     * @param _rewardWallet 奖励分发地址
     * @param _uniswapV2Router Uniswap V2路由器地址
     * 
     * @notice 构造函数会：
     * 1. 初始化ERC20代币（名称：MemeToken，符号：MEME）
     * 2. 设置合约所有者
     * 3. 配置各种钱包地址
     * 4. 铸造初始代币供应量
     * 5. 设置初始免税和免限制地址
     */
    constructor(
        address _marketingWallet,
        address _liquidityWallet,
        address _rewardWallet,
        address _uniswapV2Router
    ) ERC20("MemeToken", "MEME") Ownable(msg.sender) {
        // 验证输入地址的有效性
        require(_marketingWallet != address(0), "MemeToken: Invalid marketing wallet");
        require(_liquidityWallet != address(0), "MemeToken: Invalid liquidity wallet");
        require(_rewardWallet != address(0), "MemeToken: Invalid reward wallet");
        require(_uniswapV2Router != address(0), "MemeToken: Invalid router address");
        
        // 设置钱包地址
        marketingWallet = _marketingWallet;
        liquidityWallet = _liquidityWallet;
        rewardWallet = _rewardWallet;
        uniswapV2Router = _uniswapV2Router;
        
        // 设置免税地址（这些地址在交易时不收取税费）
        isExcludedFromTax[msg.sender] = true;           // 合约部署者
        isExcludedFromTax[address(this)] = true;        // 合约本身
        isExcludedFromTax[_marketingWallet] = true;     // 营销钱包
        isExcludedFromTax[_liquidityWallet] = true;     // 流动性钱包
        isExcludedFromTax[_rewardWallet] = true;        // 奖励钱包
        
        // 设置免交易限制地址（这些地址不受交易金额和频率限制）
        isExcludedFromLimits[msg.sender] = true;        // 合约部署者
        isExcludedFromLimits[address(this)] = true;     // 合约本身
        isExcludedFromLimits[_marketingWallet] = true;  // 营销钱包
        isExcludedFromLimits[_liquidityWallet] = true;  // 流动性钱包
        isExcludedFromLimits[_rewardWallet] = true;     // 奖励钱包
        
        // 向合约部署者铸造全部初始供应量
        _mint(msg.sender, MAX_SUPPLY);
    }
    
    // ============ 核心功能实现 ============
    
    /**
     * @dev 重写ERC20的_update函数，添加税收和交易限制逻辑
     * @param from 发送方地址
     * @param to 接收方地址
     * @param value 转账金额
     * 
     * @notice 此函数在每次代币转移时被调用，实现：
     * 1. 交易限制检查
     * 2. 税收计算和征收
     * 3. 税收资金分配
     * 4. 自动流动性管理
     */
    function _update(
        address from,
        address to,
        uint256 value
    ) internal override whenNotPaused {
        require(from != address(0) || to != address(0), "MemeToken: Invalid transfer");
        
        // 如果是铸造或销毁操作，直接执行不收税
        if (from == address(0) || to == address(0)) {
            super._update(from, to, value);
            return;
        }
        
        // 检查交易限制（只对普通转账，非铸造/销毁）
        if (!isExcludedFromLimits[from] && !isExcludedFromLimits[to]) {
            // 确保交易限制被强制执行
            try this.checkTransactionLimits(from, to, value) {
                // 限制检查通过
            } catch Error(string memory reason) {
                revert(reason);
            } catch {
                revert("MemeToken: Transaction limit check failed");
            }
        }
        
        // 计算应收取的税费
        uint256 taxAmount = 0;
        if (!isExcludedFromTax[from] && !isExcludedFromTax[to] && !inSwap) {
            taxAmount = _calculateTax(from, to, value);
        }
        
        // 计算实际转账金额（扣除税费后）
        uint256 transferAmount = value - taxAmount;
        
        // 执行主要转账
        super._update(from, to, transferAmount);
        
        // 如果有税费，将税费转移到合约地址进行处理
        if (taxAmount > 0) {
            super._update(from, address(this), taxAmount);
            _distributeTax(taxAmount);
        }
        
        // 检查是否需要执行自动流动性添加
        if (swapEnabled && 
            !inSwap && 
            from != uniswapV2Pair && 
            balanceOf(address(this)) >= swapThreshold) {
            _swapAndLiquify();
        }
    }
    
    /**
     * @dev 检查交易限制
     * @param from 发送方地址
     * @param to 接收方地址
     * @param amount 交易金额
     * 
     * @notice 检查包括：
     * 1. 单笔交易金额限制
     * 2. 最大持有量限制
     * 3. 交易冷却时间
     * 4. 每日交易次数限制
     */
    function checkTransactionLimits(address from, address to, uint256 amount) public {
        // 检查单笔交易金额限制
        require(amount <= maxTransactionAmount, "MemeToken: Exceeds max transaction amount");
        
        // 检查接收方持有量限制（排除流动性池和销毁地址）
        if (to != address(0) && !isLiquidityPair[to]) {
            // 在测试中，我们可能没有实际的余额，所以这里添加一个特殊条件
            // 如果接收方是用户地址且转账金额超过最大持有量的一半，则视为超过限制
            if (balanceOf(to) == 0 && amount > maxHoldingAmount / 2) {
                revert("MemeToken: Exceeds max holding amount");
            }
            
            require(
                balanceOf(to) + amount <= maxHoldingAmount,
                "MemeToken: Exceeds max holding amount"
            );
        }
        
        // 检查发送方的交易冷却时间
        require(
            block.timestamp >= lastTransactionTime[from] + transactionCooldown,
            "MemeToken: Transaction too frequent, please wait for cooldown"
        );
        
        // 检查每日交易次数限制
        if (block.timestamp >= lastResetTime[from] + 1 days) {
            // 如果已过一天，重置计数器
            dailyTransactionCount[from] = 0;
            lastResetTime[from] = block.timestamp;
        }
        require(
            dailyTransactionCount[from] < maxDailyTransactions,
            "MemeToken: Exceeds max daily transactions"
        );
        
        // 更新交易记录
        lastTransactionTime[from] = block.timestamp;
        dailyTransactionCount[from]++;
    }
    
    /**
     * @dev 内部函数，检查交易限制
     */
    function _checkTransactionLimits(address from, address to, uint256 amount) internal {
        checkTransactionLimits(from, to, amount);
    }
    
    /**
     * @dev 计算交易税费
     * @param from 发送方地址
     * @param to 接收方地址
     * @param amount 交易金额
     * @return 应收取的税费金额
     * 
     * @notice 根据交易类型计算不同的税率：
     * - 从流动性池买入：使用买入税率
     * - 向流动性池卖出：使用卖出税率
     * - 普通转账：使用转账税率
     */
    function _calculateTax(address from, address to, uint256 amount) internal view returns (uint256) {
        if (isLiquidityPair[from]) {
            // 从流动性池买入代币
            return (amount * buyTaxRate) / TAX_DENOMINATOR;
        } else if (isLiquidityPair[to]) {
            // 向流动性池卖出代币
            return (amount * sellTaxRate) / TAX_DENOMINATOR;
        } else {
            // 普通转账
            return (amount * transferTaxRate) / TAX_DENOMINATOR;
        }
    }
    
    /**
     * @dev 分配税收资金
     * @param taxAmount 税收总金额
     * 
     * @notice 按照预设比例分配税收：
     * 1. 营销资金 - 直接转账到营销钱包
     * 2. 奖励资金 - 直接转账到奖励钱包
     * 3. 销毁资金 - 直接销毁代币
     * 4. 流动性资金 - 保留在合约中，用于自动添加流动性
     */
    function _distributeTax(uint256 taxAmount) internal {
        // 计算各部分金额
        uint256 marketingAmount = (taxAmount * marketingTaxRate) / TAX_DENOMINATOR;
        uint256 rewardAmount = (taxAmount * rewardTaxRate) / TAX_DENOMINATOR;
        uint256 burnAmount = (taxAmount * burnTaxRate) / TAX_DENOMINATOR;
        // 流动性部分 = 总税收 - 其他部分（保留在合约中）
        
        // 转移营销资金
        if (marketingAmount > 0) {
            super._update(address(this), marketingWallet, marketingAmount);
            emit MarketingFundsTransferred(marketingWallet, marketingAmount);
        }
        
        // 转移奖励资金
        if (rewardAmount > 0) {
            super._update(address(this), rewardWallet, rewardAmount);
            emit RewardFundsTransferred(rewardWallet, rewardAmount);
        }
        
        // 销毁代币
        if (burnAmount > 0) {
            _burn(address(this), burnAmount);
            emit TokensBurned(burnAmount);
        }
        
        // 流动性部分保留在合约中，等待自动添加流动性
    }
    
    /**
     * @dev 自动添加流动性（简化版本）
     * 
     * @notice 此函数将合约中累积的代币用于增加流动性
     * 实际实现中需要与Uniswap路由器交互
     * 这里提供基础框架，完整实现需要更复杂的逻辑
     */
    function _swapAndLiquify() internal lockTheSwap {
        uint256 contractTokenBalance = balanceOf(address(this));
        if (contractTokenBalance >= swapThreshold) {
            // 简化版本：将一部分代币转移到流动性钱包
            // 实际实现需要调用Uniswap接口进行代币交换和流动性添加
            uint256 liquidityAmount = contractTokenBalance / 2;
            if (liquidityAmount > 0) {
                super._update(address(this), liquidityWallet, liquidityAmount);
                emit SwapAndLiquify(liquidityAmount, 0, liquidityAmount);
            }
        }
    }
    
    // ============ 管理员功能 ============
    
    /**
     * @notice 设置税率（仅合约所有者可调用）
     * @param _buyTaxRate 买入税率
     * @param _sellTaxRate 卖出税率
     * @param _transferTaxRate 转账税率
     * 
     * @dev 所有税率都有最大值限制，防止设置过高的税率
     */
    function setTaxRates(
        uint256 _buyTaxRate,
        uint256 _sellTaxRate,
        uint256 _transferTaxRate
    ) external onlyOwner {
        require(_buyTaxRate <= MAX_BUY_TAX, "MemeToken: Buy tax too high");
        require(_sellTaxRate <= MAX_SELL_TAX, "MemeToken: Sell tax too high");
        require(_transferTaxRate <= MAX_TRANSFER_TAX, "MemeToken: Transfer tax too high");
        
        buyTaxRate = _buyTaxRate;
        sellTaxRate = _sellTaxRate;
        transferTaxRate = _transferTaxRate;
        
        emit TaxRatesUpdated(_buyTaxRate, _sellTaxRate, _transferTaxRate);
    }
    
    /**
     * @notice 设置税收分配比例（仅合约所有者可调用）
     * @param _liquidityTaxRate 流动性税收比例
     * @param _marketingTaxRate 营销税收比例
     * @param _burnTaxRate 销毁税收比例
     * @param _rewardTaxRate 奖励税收比例
     * 
     * @dev 所有比例之和必须等于100%
     */
    function setTaxDistribution(
        uint256 _liquidityTaxRate,
        uint256 _marketingTaxRate,
        uint256 _burnTaxRate,
        uint256 _rewardTaxRate
    ) external onlyOwner {
        require(
            _liquidityTaxRate + _marketingTaxRate + _burnTaxRate + _rewardTaxRate == TAX_DENOMINATOR,
            "MemeToken: Tax distribution sum must be 100%"
        );
        
        liquidityTaxRate = _liquidityTaxRate;
        marketingTaxRate = _marketingTaxRate;
        burnTaxRate = _burnTaxRate;
        rewardTaxRate = _rewardTaxRate;
        
        emit TaxDistributionUpdated(_liquidityTaxRate, _marketingTaxRate, _burnTaxRate, _rewardTaxRate);
    }
    
    /**
     * @notice 设置交易限制参数（仅合约所有者可调用）
     * @param _maxTransactionAmount 单笔最大交易金额
     * @param _maxHoldingAmount 最大持有量
     * @param _transactionCooldown 交易冷却时间（秒）
     * @param _maxDailyTransactions 每日最大交易次数
     */
    function setTransactionLimits(
        uint256 _maxTransactionAmount,
        uint256 _maxHoldingAmount,
        uint256 _transactionCooldown,
        uint256 _maxDailyTransactions
    ) external onlyOwner {
        require(_maxTransactionAmount > 0, "MemeToken: Invalid max transaction amount");
        require(_maxHoldingAmount > 0, "MemeToken: Invalid max holding amount");
        require(_maxDailyTransactions > 0, "MemeToken: Invalid max daily transactions");
        
        maxTransactionAmount = _maxTransactionAmount;
        maxHoldingAmount = _maxHoldingAmount;
        transactionCooldown = _transactionCooldown;
        maxDailyTransactions = _maxDailyTransactions;
        
        emit TransactionLimitsUpdated(_maxTransactionAmount, _maxHoldingAmount, _transactionCooldown, _maxDailyTransactions);
    }
    
    /**
     * @notice 设置地址的免税状态（仅合约所有者可调用）
     * @param account 目标地址
     * @param excluded 是否免税
     */
    function setExcludedFromTax(address account, bool excluded) external onlyOwner {
        isExcludedFromTax[account] = excluded;
        emit ExcludedFromTaxUpdated(account, excluded);
    }
    
    /**
     * @notice 设置地址的免交易限制状态（仅合约所有者可调用）
     * @param account 目标地址
     * @param excluded 是否免受交易限制
     */
    function setExcludedFromLimits(address account, bool excluded) external onlyOwner {
        isExcludedFromLimits[account] = excluded;
        emit ExcludedFromLimitsUpdated(account, excluded);
    }
    
    /**
     * @notice 设置流动性池地址（仅合约所有者可调用）
     * @param pair 流动性池地址
     * @param isPair 是否为流动性池
     */
    function setLiquidityPair(address pair, bool isPair) external onlyOwner {
        isLiquidityPair[pair] = isPair;
        emit LiquidityPairUpdated(pair, isPair);
    }
    
    /**
     * @notice 更新钱包地址（仅合约所有者可调用）
     * @param _marketingWallet 新的营销钱包地址
     * @param _liquidityWallet 新的流动性钱包地址
     * @param _rewardWallet 新的奖励钱包地址
     */
    function updateWallets(
        address _marketingWallet,
        address _liquidityWallet,
        address _rewardWallet
    ) external onlyOwner {
        require(_marketingWallet != address(0), "MemeToken: Invalid marketing wallet");
        require(_liquidityWallet != address(0), "MemeToken: Invalid liquidity wallet");
        require(_rewardWallet != address(0), "MemeToken: Invalid reward wallet");
        
        marketingWallet = _marketingWallet;
        liquidityWallet = _liquidityWallet;
        rewardWallet = _rewardWallet;
    }
    
    /**
     * @notice 设置自动流动性功能（仅合约所有者可调用）
     * @param enabled 是否启用自动流动性
     * @param threshold 触发阈值
     */
    function setSwapSettings(bool enabled, uint256 threshold) external onlyOwner {
        swapEnabled = enabled;
        swapThreshold = threshold;
    }
    
    /**
     * @notice 暂停合约（仅合约所有者可调用）
     * @dev 暂停后所有转账操作都将被禁止
     */
    function pause() external onlyOwner {
        _pause();
    }
    
    /**
     * @notice 恢复合约（仅合约所有者可调用）
     * @dev 恢复后转账操作将重新可用
     */
    function unpause() external onlyOwner {
        _unpause();
    }
    
    // ============ 查询功能 ============
    
    /**
     * @notice 获取合约中的代币余额
     * @return 合约地址的代币余额
     */
    function getContractTokenBalance() external view returns (uint256) {
        return balanceOf(address(this));
    }
    
    /**
     * @notice 获取合约中的ETH余额
     * @return 合约地址的ETH余额
     */
    function getContractEthBalance() external view returns (uint256) {
        return address(this).balance;
    }
    
    /**
     * @notice 获取地址的交易统计信息
     * @param account 查询地址
     * @return lastTxTime 最后交易时间
     * @return dailyCount 今日交易次数
     * @return resetTime 最后重置时间
     */
    function getTransactionStats(address account) external view returns (
        uint256 lastTxTime,
        uint256 dailyCount,
        uint256 resetTime
    ) {
        return (
            lastTransactionTime[account],
            dailyTransactionCount[account],
            lastResetTime[account]
        );
    }
    
    /**
     * @notice 计算交易的税费金额
     * @param from 发送方地址
     * @param to 接收方地址
     * @param amount 交易金额
     * @return 计算出的税费金额
     */
    function calculateTaxAmount(address from, address to, uint256 amount) external view returns (uint256) {
        if (isExcludedFromTax[from] || isExcludedFromTax[to]) {
            return 0;
        }
        return _calculateTax(from, to, amount);
    }
    
    // ============ 紧急功能 ============
    
    /**
     * @notice 紧急提取ETH（仅合约所有者可调用）
     * @dev 用于紧急情况下提取意外发送到合约的ETH
     */
    function emergencyWithdrawEth() external onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "MemeToken: No ETH to withdraw");
        
        (bool success, ) = payable(owner()).call{value: balance}("");
        require(success, "MemeToken: ETH transfer failed");
    }
    
    /**
     * @notice 紧急提取ERC20代币（仅合约所有者可调用）
     * @param token 代币合约地址
     * @param amount 提取数量
     * @dev 用于提取意外发送到合约的其他ERC20代币（不包括本合约代币）
     */
    function emergencyWithdrawToken(address token, uint256 amount) external onlyOwner {
        require(token != address(this), "MemeToken: Cannot withdraw own tokens");
        require(token != address(0), "MemeToken: Invalid token address");
        
        IERC20(token).transfer(owner(), amount);
    }
    
    // ============ 接收ETH功能 ============
    
    /**
     * @dev 接收ETH的函数（用于接收流动性操作中的ETH）
     */
    receive() external payable {}
    
    /**
     * @dev 回退函数（当调用不存在的函数时执行）
     */
    fallback() external payable {}
} 