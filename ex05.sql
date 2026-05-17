DELIMITER //

DROP TRIGGER IF EXISTS AutoDeductWallet //

CREATE TRIGGER AutoDeductWallet
BEFORE INSERT ON Service_Usages
FOR EACH ROW
BEGIN
    DECLARE v_service_price  DECIMAL(10,2);
    DECLARE v_wallet_balance DECIMAL(10,2);
    DECLARE v_wallet_status  VARCHAR(20);

    -- Bước 1: Tra cứu đơn giá dịch vụ
    SELECT price INTO v_service_price
    FROM Services
    WHERE service_id = NEW.service_id;

    -- Bước 2: Tra cứu thông tin ví của bệnh nhân
    SELECT balance, status INTO v_wallet_balance, v_wallet_status
    FROM Wallets
    WHERE patient_id = NEW.patient_id;

    -- Bước 3: Kiểm tra ràng buộc — Thẻ khóa
    IF v_wallet_status = 'Inactive' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Thất bại: Ví trả trước đang bị khóa';
    END IF;

    -- Bước 4: Kiểm tra ràng buộc — Cháy ví
    IF v_wallet_balance < v_service_price THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Thất bại: Số dư ví không đủ để thanh toán';
    END IF;

    -- Bước 5: Ghi giá vào cột actual_price của dòng đang INSERT
    SET NEW.actual_price = v_service_price;

    -- Bước 6: Trừ tiền trong ví
    UPDATE Wallets
    SET balance = balance - v_service_price
    WHERE patient_id = NEW.patient_id;

END //

DELIMITER ;

-- Case 1: Hợp lệ — Ví Active, đủ tiền
INSERT INTO Service_Usages (patient_id, service_id)
VALUES (1, 1);

-- Kiểm tra tiền đã bị trừ: 500,000 - 150,000 = 350,000
SELECT patient_id, balance, status
FROM Wallets
WHERE patient_id = 1;

-- Case 2: Ví bị khóa (Inactive)
INSERT INTO Service_Usages (patient_id, service_id)
VALUES (2, 1);
-- Kỳ vọng: "Thất bại: Ví trả trước đang bị khóa"
-- Không có dòng nào được thêm vào Service_Usages, ví không bị trừ tiền

-- Case 3: Cháy ví — balance=50k < price=200k
INSERT INTO Service_Usages (patient_id, service_id)
VALUES (3, 2);
-- Kỳ vọng: "Thất bại: Số dư ví không đủ để thanh toán"
-- Không có dòng nào được thêm vào Service_Usages, ví không bị trừ tiền