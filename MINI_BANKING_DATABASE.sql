-- Tạo Database
CREATE DATABASE MiniBankingDB;
GO
USE MiniBankingDB;
GO

-- 1. Bảng Customer
CREATE TABLE Customer (
    CustomerID INT IDENTITY(1,1) PRIMARY KEY,
    FullName NVARCHAR(100) NOT NULL,
    Phone VARCHAR(15),
    Email VARCHAR(100),
    CreatedAt DATETIME DEFAULT GETDATE()
);
GO

-- 2. Bảng Account
CREATE TABLE Account (
    AccountID INT IDENTITY(100000,1) PRIMARY KEY,
    CustomerID INT NOT NULL,
    Balance DECIMAL(18,2) DEFAULT 0,
    AccountType NVARCHAR(50),
    Status NVARCHAR(20) DEFAULT 'Active',
    CreatedAt DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID)
);
GO

-- 3. Bảng TransactionHistory
CREATE TABLE TransactionHistory (
    TransactionID INT IDENTITY(1,1) PRIMARY KEY,
    AccountID INT NOT NULL,
    Amount DECIMAL(18,2) NOT NULL,
    TransactionType NVARCHAR(20),  -- Deposit / Withdraw / Transfer
    Description NVARCHAR(255),
    CreatedAt DATETIME DEFAULT GETDATE(),
    FOREIGN KEY (AccountID) REFERENCES Account(AccountID)
);
GO

-- 4. Bảng Logs (Trigger sử dụng)
CREATE TABLE ActionLog (
    LogID INT IDENTITY(1,1) PRIMARY KEY,
    AccountID INT,
    Action NVARCHAR(100),
    OldBalance DECIMAL(18,2),
    NewBalance DECIMAL(18,2),
    LogTime DATETIME DEFAULT GETDATE()
);
GO

--DỮ LIỆU MẪU----
-- Customer
INSERT INTO Customer (FullName, Phone, Email)
VALUES ('Nguyen Van A', '0901234567', 'a@example.com'),
       ('Tran Thi B', '0912345678', 'b@example.com');

-- Account
INSERT INTO Account (CustomerID, Balance, AccountType)
VALUES (1, 5000000, 'Saving'),
       (2, 2000000, 'Checking');
GO



--Stored Procedure - Chuyển khoản
CREATE PROCEDURE TransferMoney
    @FromAccount INT,
    @ToAccount INT,
    @Amount DECIMAL(18,2)
AS
BEGIN
    SET NOCOUNT ON;

    -- Check tồn tại tài khoản
    IF NOT EXISTS (SELECT 1 FROM Account WHERE AccountID = @FromAccount)
    BEGIN
        RAISERROR ('Source account does not exist', 16, 1);
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM Account WHERE AccountID = @ToAccount)
    BEGIN
        RAISERROR ('Destination account does not exist', 16, 1);
        RETURN;
    END

    -- Check số dư
    DECLARE @CurrentBalance DECIMAL(18,2);
    SELECT @CurrentBalance = Balance FROM Account WHERE AccountID = @FromAccount;

    IF @CurrentBalance < @Amount
    BEGIN
        RAISERROR ('Insufficient balance', 16, 1);
        RETURN;
    END

    -- Thực hiện giao dịch
    BEGIN TRANSACTION;

    UPDATE Account
    SET Balance = Balance - @Amount
    WHERE AccountID = @FromAccount;

    UPDATE Account
    SET Balance = Balance + @Amount
    WHERE AccountID = @ToAccount;

    -- Log transaction
    INSERT INTO TransactionHistory (AccountID, Amount, TransactionType, Description)
    VALUES (@FromAccount, @Amount * -1, 'Transfer', 'Transfer to account ' + CAST(@ToAccount AS NVARCHAR(20)));

    INSERT INTO TransactionHistory (AccountID, Amount, TransactionType, Description)
    VALUES (@ToAccount, @Amount, 'Transfer', 'Transfer from account ' + CAST(@FromAccount AS NVARCHAR(20)));

    COMMIT TRANSACTION;
END;
GO


--Function - Kiểm tra số dư
CREATE FUNCTION CheckBalance(@AccountID INT)
RETURNS DECIMAL(18,2)
AS
BEGIN
    DECLARE @Balance DECIMAL(18,2);
    SELECT @Balance = Balance FROM Account WHERE AccountID = @AccountID;
    RETURN @Balance;
END;
GO




--Trigger - Ghi log khi tài khoản thay đổi số dư
CREATE TRIGGER trg_UpdateBalance
ON Account
AFTER UPDATE
AS
BEGIN
    INSERT INTO ActionLog (AccountID, Action, OldBalance, NewBalance)
    SELECT
        i.AccountID,
        'Balance updated',
        d.Balance,
        i.Balance
    FROM inserted i
    JOIN deleted d ON i.AccountID = d.AccountID;
END;
GO




--Test chuyển khoản
EXEC TransferMoney
     @FromAccount = 100000,
     @ToAccount = 100001,
     @Amount = 1000000;



--Xem lịch sử giao dịch
SELECT * FROM TransactionHistory ORDER BY CreatedAt DESC;
--Xem log
SELECT * FROM ActionLog;
