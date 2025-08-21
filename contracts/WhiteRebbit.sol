// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/// @title White Rebbit (REB)
/// @notice ERC20 з комісіями на burn/tech/lottery та керованими гаманцями
contract WhiteRebbit is ERC20, Ownable {
    // --- базові пункти (bp): 10000 = 100% ---
    uint16 public burnFeeBP     = 100;  // 1%
    uint16 public techFeeBP     = 200;  // 2%
    uint16 public lotteryFeeBP  = 200;  // 2%

    address public techWallet;        // куди йде технічний податок
    address public lotteryWallet;     // куди йде лотерейний податок

    bool public tradingEnabled = false;
    mapping(address => bool) public isFeeExempt;

    // --- Події ---
    event TradingEnabled();
    event SetFeeExempt(address indexed account, bool isExempt);
    event SetTechWallet(address indexed oldWallet, address indexed newWallet);
    event SetLotteryWallet(address indexed oldWallet, address indexed newWallet);
    event SetFees(uint16 burnBP, uint16 techBP, uint16 lotteryBP);

    constructor(
        address initialOwner,
        address _techWallet,
        address _lotteryWallet,
        uint256 initialSupply   // у токенах (буде помножено на 10^decimals)
    ) ERC20("White Rebbit", "REB") Ownable(initialOwner) {
        require(_techWallet    != address(0), "Tech: zero");
        require(_lotteryWallet != address(0), "Lottery: zero");

        techWallet    = _techWallet;
        lotteryWallet = _lotteryWallet;

        // власника та службові гаманці зробимо безкомісійними
        isFeeExempt[initialOwner]  = true;
        isFeeExempt[address(this)] = true;
        isFeeExempt[_techWallet]   = true;
        isFeeExempt[_lotteryWallet]= true;

        _mint(initialOwner, initialSupply * 10**decimals());
    }

    // --- Керування торгами/комісіями/винятками ---
    function enableTrading() external onlyOwner {
        tradingEnabled = true;
        emit TradingEnabled();
    }

    function setFeeExempt(address account, bool exempt) external onlyOwner {
        isFeeExempt[account] = exempt;
        emit SetFeeExempt(account, exempt);
    }

    function setFees(uint16 _burnBP, uint16 _techBP, uint16 _lotteryBP) external onlyOwner {
        // опціонально можна обмежити сумарну комісію, наприклад <= 1000 (10%)
        // require(_burnBP + _techBP + _lotteryBP <= 1000, "fee too high");
        burnFeeBP    = _burnBP;
        techFeeBP    = _techBP;
        lotteryFeeBP = _lotteryBP;
        emit SetFees(_burnBP, _techBP, _lotteryBP);
    }

    // --- Оновлення гаманців (жодних дублювань) ---
    /// Одночасно виставити обидва гаманці
    function setWallets(address _techWallet, address _lotteryWallet) external onlyOwner {
        require(_techWallet    != address(0), "Tech: zero");
        require(_lotteryWallet != address(0), "Lottery: zero");
        address oldTech = techWallet;
        address oldLot  = lotteryWallet;

        techWallet    = _techWallet;
        lotteryWallet = _lotteryWallet;

        emit SetTechWallet(oldTech, _techWallet);
        emit SetLotteryWallet(oldLot, _lotteryWallet);
    }

    /// Окремо — технічний гаманець
    function setTechWallet(address newWallet) external onlyOwner {
        require(newWallet != address(0), "Tech: zero");
        address old = techWallet;
        techWallet = newWallet;
        emit SetTechWallet(old, newWallet);
    }

    /// Окремо — лотерейний гаманець
    function setLotteryWallet(address newWallet) external onlyOwner {
        require(newWallet != address(0), "Lottery: zero");
        address old = lotteryWallet;
        lotteryWallet = newWallet;
        emit SetLotteryWallet(old, newWallet);
    }

    // --- Перевизначений трансфер з нарахуванням комісій ---
    function _update(address from, address to, uint256 amount) internal override {
        // якщо торги не ввімкнені — дозволяємо лише owner/винятки/мінт/спалення
        if (!tradingEnabled) {
            bool mintBurn = (from == address(0) || to == address(0));
            bool ownerOrExempt =
                from == owner() || to == owner() || isFeeExempt[from] || isFeeExempt[to];
            require(mintBurn || ownerOrExempt, "Trading not enabled");
        }

        uint256 sendAmt = amount;

        // Комісії лише коли обидві сторони не винятки і не мінт/спалення
        if (
            tradingEnabled &&
            from != address(0) && to != address(0) &&
            !isFeeExempt[from] && !isFeeExempt[to]
        ) {
            uint256 burnAmt = (amount * burnFeeBP) / 10000;
            uint256 techAmt = (amount * techFeeBP) / 10000;
            uint256 lotAmt  = (amount * lotteryFeeBP) / 10000;

            uint256 fees = burnAmt + techAmt + lotAmt;
            if (fees > 0) {
                sendAmt = amount - fees;

                if (burnAmt > 0) {
                    _burn(from, burnAmt);
                }
                if (techAmt > 0) {
                    super._update(from, techWallet, techAmt);
                }
                if (lotAmt > 0) {
                    super._update(from, lotteryWallet, lotAmt);
                }
            }
        }

        super._update(from, to, sendAmt);
    }
}
