-- 00_create_database.sql
-- CookingCompetitionDB veritabanını varsa düşürür ve Turkish_100_CI_AS collation ile yeniden oluşturur.
-- DİKKAT: Tüm veriyi siler. Yalnızca geliştirme ortamında ya da run_all.ps1 ile çalıştırılır.

SET NOCOUNT ON;
USE master;
GO

-- Açık bağlantıları kapatıp mevcut veritabanını düşürür.
IF DB_ID(N'CookingCompetitionDB') IS NOT NULL
BEGIN
    ALTER DATABASE CookingCompetitionDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE CookingCompetitionDB;
END;
GO

-- Veritabanını Türkçe collation ile oluşturur (DESIGN.md bölüm 2).
CREATE DATABASE CookingCompetitionDB COLLATE Turkish_100_CI_AS;
GO

PRINT N'CookingCompetitionDB oluşturuldu.';
GO
