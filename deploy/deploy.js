const { ethers } = require("hardhat");

/**
 * Meme代币智能合约部署脚本
 * 
 * 本脚本将执行以下操作：
 * 1. 部署MemeToken合约
 * 2. 配置初始参数（税率、限制等）
 * 3. 设置必要的地址权限
 * 4. 验证部署结果
 * 5. 输出部署信息和后续操作指南
 * 
 * @author AI Assistant
 * @notice 部署前请确保网络配置正确且账户有足够的ETH用于gas费用
 */

async function main() {
    console.log("=".repeat(80));
    console.log("🚀 开始部署 Meme代币智能合约");
    console.log("=".repeat(80));
    
    // ============ 步骤1: 获取部署环境信息 ============
    
    // 获取部署者账户
    const [deployer] = await ethers.getSigners();
    console.log("\n📋 部署环境信息:");
    console.log("┌─────────────────────────────────────────────────┐");
    console.log(`│ 部署者地址: ${deployer.address}`);
    
    // 获取账户余额
    const balance = await deployer.provider.getBalance(deployer.address);
    console.log(`│ 账户余额:   ${ethers.formatEther(balance)} ETH`);
    
    // 获取网络信息
    const network = await ethers.provider.getNetwork();
    console.log(`│ 网络名称:   ${network.name}`);
    console.log(`│ 链ID:       ${network.chainId}`);
    console.log("└─────────────────────────────────────────────────┘");
    
    // 检查余额是否足够
    const minimumBalance = ethers.parseEther("0.1"); // 最少需要0.1 ETH
    if (balance < minimumBalance) {
        console.log("❌ 错误: 账户余额不足，建议至少准备0.1 ETH用于部署");
        process.exit(1);
    }
    
    // ============ 步骤2: 配置部署参数 ============
    
    console.log("\n⚙️  配置部署参数:");
    
    // 根据网络配置Uniswap V2路由器地址
    let uniswapV2Router;
    if (network.chainId === 1n) {
        // 以太坊主网
        uniswapV2Router = "0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D";
        console.log("🌐 检测到以太坊主网环境");
    } else if (network.chainId === 5n) {
        // Goerli测试网
        uniswapV2Router = "0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D";
        console.log("🧪 检测到Goerli测试网环境");
    } else if (network.chainId === 11155111n) {
        // Sepolia测试网
        uniswapV2Router = "0xC532a74256D3Db4D4444457C2C4C1056B4e3Db4D";
        console.log("🧪 检测到Sepolia测试网环境");
    } else if (network.chainId === 31337n) {
        // 本地Hardhat网络
        uniswapV2Router = "0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D";
        console.log("🏠 检测到本地Hardhat网络环境");
    } else {
        // 其他网络，使用默认地址
        uniswapV2Router = "0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D";
        console.log(`🔗 检测到其他网络环境 (ChainID: ${network.chainId})`);
    }
    
    // 配置钱包地址（在生产环境中应该使用不同的地址）
    const walletConfig = {
        marketingWallet: deployer.address,  // 营销钱包（可以修改为专门的营销地址）
        liquidityWallet: deployer.address, // 流动性钱包（可以修改为专门的流动性管理地址）
        rewardWallet: deployer.address,    // 奖励钱包（可以修改为专门的奖励分发地址）
        uniswapV2Router: uniswapV2Router   // Uniswap V2路由器地址
    };
    
    console.log("┌─────────────────────────────────────────────────┐");
    console.log(`│ 营销钱包:     ${walletConfig.marketingWallet}`);
    console.log(`│ 流动性钱包:   ${walletConfig.liquidityWallet}`);
    console.log(`│ 奖励钱包:     ${walletConfig.rewardWallet}`);
    console.log(`│ Uniswap路由:  ${walletConfig.uniswapV2Router}`);
    console.log("└─────────────────────────────────────────────────┘");
    
    // ============ 步骤3: 部署合约 ============
    
    console.log("\n🔨 开始部署MemeToken合约...");
    
    // 获取合约工厂
    const MemeToken = await ethers.getContractFactory("MemeToken");
    
    // 显示部署进度
    console.log("⏳ 正在部署合约，请等待...");
    
    // 部署合约
    const memeToken = await MemeToken.deploy(
        walletConfig.marketingWallet,
        walletConfig.liquidityWallet,
        walletConfig.rewardWallet,
        walletConfig.uniswapV2Router
    );
    
    // 等待部署完成
    await memeToken.waitForDeployment();
    
    // 获取合约地址
    const contractAddress = await memeToken.getAddress();
    
    console.log("✅ 合约部署成功!");
    console.log(`📍 合约地址: ${contractAddress}`);
    
    // ============ 步骤4: 验证部署结果 ============
    
    console.log("\n🔍 验证部署结果:");
    
    try {
        // 验证基本信息
        const name = await memeToken.name();
        const symbol = await memeToken.symbol();
        const totalSupply = await memeToken.totalSupply();
        const decimals = await memeToken.decimals();
        const owner = await memeToken.owner();
        
        console.log("┌─────────────────────────────────────────────────┐");
        console.log(`│ 代币名称:     ${name}`);
        console.log(`│ 代币符号:     ${symbol}`);
        console.log(`│ 小数位数:     ${decimals}`);
        console.log(`│ 总供应量:     ${ethers.formatEther(totalSupply)}`);
        console.log(`│ 合约所有者:   ${owner}`);
        console.log("└─────────────────────────────────────────────────┘");
        
        // 验证初始余额
        const deployerBalance = await memeToken.balanceOf(deployer.address);
        console.log(`✅ 部署者代币余额: ${ethers.formatEther(deployerBalance)}`);
        
        // 验证初始配置
        const buyTax = await memeToken.buyTaxRate();
        const sellTax = await memeToken.sellTaxRate();
        const transferTax = await memeToken.transferTaxRate();
        
        console.log(`✅ 初始税率配置 - 买入:${buyTax}% 卖出:${sellTax}% 转账:${transferTax}%`);
        
    } catch (error) {
        console.log("❌ 验证过程中出现错误:", error.message);
    }
    
    // ============ 步骤5: 配置初始参数 ============
    
    console.log("\n⚙️  配置合约初始参数:");
    
    try {
        // 配置税率（可以根据需要修改）
        const taxConfig = {
            buyTax: 5,      // 买入税 5%
            sellTax: 10,    // 卖出税 10%
            transferTax: 2  // 转账税 2%
        };
        
        console.log("🔧 设置税率...");
        const taxTx = await memeToken.setTaxRates(
            taxConfig.buyTax,
            taxConfig.sellTax,
            taxConfig.transferTax
        );
        await taxTx.wait();
        console.log("✅ 税率设置完成");
        
        // 配置税收分配比例
        const distributionConfig = {
            liquidity: 40,  // 40% 用于流动性
            marketing: 30,  // 30% 用于营销
            burn: 20,       // 20% 用于销毁
            reward: 10      // 10% 用于奖励
        };
        
        console.log("🔧 设置税收分配比例...");
        const distributionTx = await memeToken.setTaxDistribution(
            distributionConfig.liquidity,
            distributionConfig.marketing,
            distributionConfig.burn,
            distributionConfig.reward
        );
        await distributionTx.wait();
        console.log("✅ 税收分配比例设置完成");
        
        // 配置交易限制
        const limitsConfig = {
            maxTransaction: ethers.parseEther("10000000"),  // 单笔最大1000万代币
            maxHolding: ethers.parseEther("50000000"),      // 最大持有5000万代币
            cooldown: 30,                                   // 冷却时间30秒
            maxDaily: 10                                    // 每日最多10次交易
        };
        
        console.log("🔧 设置交易限制...");
        const limitsTx = await memeToken.setTransactionLimits(
            limitsConfig.maxTransaction,
            limitsConfig.maxHolding,
            limitsConfig.cooldown,
            limitsConfig.maxDaily
        );
        await limitsTx.wait();
        console.log("✅ 交易限制设置完成");
        
        // 配置自动流动性
        console.log("🔧 设置自动流动性参数...");
        const swapTx = await memeToken.setSwapSettings(
            true,                                    // 启用自动流动性
            ethers.parseEther("1000000")            // 阈值100万代币
        );
        await swapTx.wait();
        console.log("✅ 自动流动性参数设置完成");
        
    } catch (error) {
        console.log("❌ 参数配置过程中出现错误:", error.message);
        console.log("⚠️  您可以稍后手动调用相关函数进行配置");
    }
    
    // ============ 步骤6: 输出部署总结 ============
    
    console.log("\n" + "=".repeat(80));
    console.log("🎉 部署完成！合约部署总结");
    console.log("=".repeat(80));
    
    // 创建部署信息对象
    const deploymentInfo = {
        network: {
            name: network.name,
            chainId: network.chainId.toString(),
            isTestnet: network.chainId !== 1n
        },
        contract: {
            name: "MemeToken",
            symbol: "MEME",
            address: contractAddress,
            deployer: deployer.address,
            deploymentTime: new Date().toISOString()
        },
        configuration: {
            taxRates: {
                buyTax: 5,
                sellTax: 10,
                transferTax: 2
            },
            taxDistribution: {
                liquidity: 40,
                marketing: 30,
                burn: 20,
                reward: 10
            },
            transactionLimits: {
                maxTransaction: "10,000,000 MEME",
                maxHolding: "50,000,000 MEME",
                cooldown: "30 seconds",
                maxDaily: "10 transactions"
            },
            wallets: {
                marketing: walletConfig.marketingWallet,
                liquidity: walletConfig.liquidityWallet,
                reward: walletConfig.rewardWallet
            }
        }
    };
    
    // 输出格式化的部署信息
    console.log("📋 合约信息:");
    console.log(`   地址: ${deploymentInfo.contract.address}`);
    console.log(`   网络: ${deploymentInfo.network.name} (ChainID: ${deploymentInfo.network.chainId})`);
    console.log(`   部署者: ${deploymentInfo.contract.deployer}`);
    console.log(`   部署时间: ${deploymentInfo.contract.deploymentTime}`);
    
    console.log("\n⚙️  配置信息:");
    console.log("   税率配置:");
    console.log(`     • 买入税: ${deploymentInfo.configuration.taxRates.buyTax}%`);
    console.log(`     • 卖出税: ${deploymentInfo.configuration.taxRates.sellTax}%`);
    console.log(`     • 转账税: ${deploymentInfo.configuration.taxRates.transferTax}%`);
    
    console.log("   税收分配:");
    console.log(`     • 流动性: ${deploymentInfo.configuration.taxDistribution.liquidity}%`);
    console.log(`     • 营销: ${deploymentInfo.configuration.taxDistribution.marketing}%`);
    console.log(`     • 销毁: ${deploymentInfo.configuration.taxDistribution.burn}%`);
    console.log(`     • 奖励: ${deploymentInfo.configuration.taxDistribution.reward}%`);
    
    console.log("   交易限制:");
    console.log(`     • 单笔最大: ${deploymentInfo.configuration.transactionLimits.maxTransaction}`);
    console.log(`     • 最大持有: ${deploymentInfo.configuration.transactionLimits.maxHolding}`);
    console.log(`     • 冷却时间: ${deploymentInfo.configuration.transactionLimits.cooldown}`);
    console.log(`     • 每日限制: ${deploymentInfo.configuration.transactionLimits.maxDaily}`);
    
    // ============ 步骤7: 后续操作指南 ============
    
    console.log("\n📚 后续操作指南:");
    console.log("━".repeat(50));
    
    console.log("1. 🏊‍♂️ 创建流动性池:");
    console.log("   • 前往 Uniswap V2 (app.uniswap.org)");
    console.log("   • 选择 '添加流动性'");
    console.log(`   • 输入代币地址: ${contractAddress}`);
    console.log("   • 添加 ETH/MEME 交易对");
    console.log("   • 建议初始流动性: 至少 1 ETH + 对应数量的MEME代币");
    
    console.log("\n2. ⚙️  配置流动性池地址:");
    console.log("   • 复制创建的流动性池地址");
    console.log("   • 调用合约的 setLiquidityPair(poolAddress, true) 函数");
    console.log("   • 这样合约才能正确识别买入/卖出交易");
    
    console.log("\n3. 🧪 测试合约功能:");
    console.log("   • 运行测试: npx hardhat test");
    console.log("   • 测试转账功能和税收机制");
    console.log("   • 验证交易限制是否正常工作");
    
    console.log("\n4. 🔐 安全建议:");
    console.log("   • 在主网部署前进行充分测试");
    console.log("   • 考虑进行专业的安全审计");
    console.log("   • 准备多签钱包管理合约所有权");
    console.log("   • 设置不同地址作为各种钱包");
    
    console.log("\n5. 📊 监控和管理:");
    console.log("   • 定期检查合约余额和税收分配");
    console.log("   • 根据市场情况调整税率和限制");
    console.log("   • 监控流动性池状况");
    console.log("   • 准备社区治理机制");
    
    // ============ 步骤8: 验证命令 ============
    
    if (network.chainId !== 31337n) { // 不是本地网络
        console.log("\n🔍 合约验证命令:");
        console.log("━".repeat(50));
        console.log("# Etherscan验证 (如果支持的话):");
        console.log(`npx hardhat verify --network ${network.name} ${contractAddress} \\`);
        console.log(`  "${walletConfig.marketingWallet}" \\`);
        console.log(`  "${walletConfig.liquidityWallet}" \\`);
        console.log(`  "${walletConfig.rewardWallet}" \\`);
        console.log(`  "${walletConfig.uniswapV2Router}"`);
    }
    
    // ============ 步骤9: 保存部署信息 ============
    
    console.log("\n💾 保存部署信息...");
    try {
        const fs = require('fs');
        const deploymentData = {
            ...deploymentInfo,
            verificationCommand: network.chainId !== 31337n ? 
                `npx hardhat verify --network ${network.name} ${contractAddress} "${walletConfig.marketingWallet}" "${walletConfig.liquidityWallet}" "${walletConfig.rewardWallet}" "${walletConfig.uniswapV2Router}"` 
                : "本地网络无需验证"
        };
        
        // 创建deployments目录（如果不存在）
        if (!fs.existsSync('deployments')) {
            fs.mkdirSync('deployments');
        }
        
        // 保存部署信息到JSON文件
        const filename = `deployments/${network.name}-${Date.now()}.json`;
        fs.writeFileSync(filename, JSON.stringify(deploymentData, null, 2));
        console.log(`✅ 部署信息已保存到: ${filename}`);
        
    } catch (error) {
        console.log("⚠️  保存部署信息失败:", error.message);
    }
    
    // ============ 完成 ============
    
    console.log("\n" + "=".repeat(80));
    console.log("🚀 部署脚本执行完成！");
    console.log("📞 如遇问题，请查看日志或联系开发团队");
    console.log("=".repeat(80));
    
    return {
        contractAddress,
        deploymentInfo
    };
}

// 错误处理和脚本执行
main()
    .then((result) => {
        console.log(`\n✅ 部署成功完成！合约地址: ${result.contractAddress}`);
        process.exit(0);
    })
    .catch((error) => {
        console.error("\n❌ 部署过程中发生错误:");
        console.error("━".repeat(50));
        console.error("错误类型:", error.name || "未知错误");
        console.error("错误信息:", error.message);
        
        if (error.code) {
            console.error("错误代码:", error.code);
        }
        
        if (error.transaction) {
            console.error("失败交易:", error.transaction);
        }
        
        console.error("\n🔧 可能的解决方案:");
        console.error("1. 检查账户余额是否足够支付gas费用");
        console.error("2. 确认网络配置是否正确");
        console.error("3. 检查代码是否有语法错误");
        console.error("4. 尝试增加gas限制");
        console.error("5. 检查网络连接是否稳定");
        
        console.error("\n" + "=".repeat(50));
        process.exit(1);
    }); 