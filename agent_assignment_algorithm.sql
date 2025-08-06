-- SPACE TRAVEL AGENT ASSIGNMENT ALGORITHM
-- Real-time SQL-based agent matching system

-- ==========================================
-- STORED PROCEDURE: Agent Assignment Algorithm
-- ==========================================

-- Note: This is written for PostgreSQL/MySQL syntax
-- For SQLite, you'll need to run the CTE queries directly

-- Main assignment function
CREATE OR REPLACE FUNCTION assign_best_agents(
    p_customer_name VARCHAR(100),
    p_communication_method VARCHAR(20),
    p_lead_source VARCHAR(20),
    p_destination VARCHAR(50),
    p_launch_location VARCHAR(100)
)
RETURNS TABLE (
    rank_position INT,
    agent_id INT,
    agent_name VARCHAR(100),
    department VARCHAR(50),
    total_score DECIMAL(10,2),
    conversion_rate DECIMAL(5,2),
    avg_revenue DECIMAL(12,2),
    customer_rating DECIMAL(3,1),
    specialization_bonus DECIMAL(5,2),
    communication_bonus DECIMAL(5,2),
    lead_source_bonus DECIMAL(5,2),
    recommendation_reason VARCHAR(500)
) AS $$
BEGIN
    RETURN QUERY
    WITH 
    -- Calculate base agent metrics
    agent_base_metrics AS (
        SELECT 
            sta.AgentID,
            sta.FirstName || ' ' || sta.LastName as agent_name,
            sta.DepartmentName,
            sta.AverageCustomerServiceRating,
            sta.YearsOfService,
            COUNT(ah.AssignmentID) as total_assignments,
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
            COALESCE(
                COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / 
                NULLIF(COUNT(ah.AssignmentID), 0), 
                0
            ) as conversion_rate,
            COALESCE(
                AVG(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue END), 
                0
            ) as avg_revenue_per_booking
        FROM space_travel_agents sta
        LEFT JOIN assignment_history ah ON sta.AgentID = ah.AgentID
        LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
        GROUP BY sta.AgentID, sta.FirstName, sta.LastName, sta.DepartmentName, 
                 sta.AverageCustomerServiceRating, sta.YearsOfService
    ),
    
    -- Calculate destination specialization
    destination_specialization AS (
        SELECT 
            ah.AgentID,
            COALESCE(
                COUNT(CASE WHEN b.BookingStatus = 'Confirmed' AND b.Destination = p_destination THEN 1 END) * 100.0 / 
                NULLIF(COUNT(CASE WHEN b.Destination = p_destination THEN 1 END), 0),
                0
            ) as destination_conversion_rate,
            COUNT(CASE WHEN b.Destination = p_destination THEN 1 END) as destination_assignments
        FROM assignment_history ah
        LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
        WHERE b.Destination = p_destination OR b.Destination IS NULL
        GROUP BY ah.AgentID
    ),
    
    -- Calculate communication method performance
    communication_performance AS (
        SELECT 
            ah.AgentID,
            COALESCE(
                COUNT(CASE WHEN b.BookingStatus = 'Confirmed' AND ah.CommunicationMethod = p_communication_method THEN 1 END) * 100.0 / 
                NULLIF(COUNT(CASE WHEN ah.CommunicationMethod = p_communication_method THEN 1 END), 0),
                0
            ) as comm_conversion_rate,
            COUNT(CASE WHEN ah.CommunicationMethod = p_communication_method THEN 1 END) as comm_assignments
        FROM assignment_history ah
        LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
        WHERE ah.CommunicationMethod = p_communication_method
        GROUP BY ah.AgentID
    ),
    
    -- Calculate lead source performance
    lead_source_performance AS (
        SELECT 
            ah.AgentID,
            COALESCE(
                COUNT(CASE WHEN b.BookingStatus = 'Confirmed' AND ah.LeadSource = p_lead_source THEN 1 END) * 100.0 / 
                NULLIF(COUNT(CASE WHEN ah.LeadSource = p_lead_source THEN 1 END), 0),
                0
            ) as lead_conversion_rate,
            COUNT(CASE WHEN ah.LeadSource = p_lead_source THEN 1 END) as lead_assignments
        FROM assignment_history ah
        LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
        WHERE ah.LeadSource = p_lead_source
        GROUP BY ah.AgentID
    ),
    
    -- Department-destination matching
    dept_destination_match AS (
        SELECT 
            sta.AgentID,
            CASE 
                WHEN sta.DepartmentName = 'Premium Bookings' AND p_destination IN ('Mars', 'Ganymede') THEN 15
                WHEN sta.DepartmentName = 'Luxury Voyages' AND p_destination IN ('Europa', 'Titan') THEN 15
                WHEN sta.DepartmentName = 'Interplanetary Sales' AND p_destination = 'Venus' THEN 15
                ELSE 0
            END as dept_match_bonus
        FROM space_travel_agents sta
    ),
    
    -- Calculate final scores
    agent_scores AS (
        SELECT 
            abm.AgentID,
            abm.agent_name,
            abm.DepartmentName,
            abm.conversion_rate,
            abm.avg_revenue_per_booking,
            abm.AverageCustomerServiceRating,
            
            -- Specialization bonuses
            COALESCE(ds.destination_conversion_rate, abm.conversion_rate) * 0.3 as destination_bonus,
            COALESCE(cp.comm_conversion_rate, abm.conversion_rate) * 0.2 as communication_bonus,
            COALESCE(lsp.lead_conversion_rate, abm.conversion_rate) * 0.2 as lead_source_bonus,
            COALESCE(ddm.dept_match_bonus, 0) as dept_bonus,
            
            -- Base scoring components (0-100 scale)
            (abm.conversion_rate * 0.4) as conversion_score,
            (abm.AverageCustomerServiceRating / 5.0 * 100 * 0.25) as satisfaction_score,
            (CASE 
                WHEN abm.avg_revenue_per_booking > 0 THEN 
                    (abm.avg_revenue_per_booking / 200000.0 * 100 * 0.25)  -- Normalize to max ~200k
                ELSE 0 
            END) as revenue_score,
            (abm.YearsOfService / 20.0 * 100 * 0.1) as experience_score,
            
            -- Assignment counts for weighting
            abm.total_assignments,
            COALESCE(ds.destination_assignments, 0) as dest_assignments,
            COALESCE(cp.comm_assignments, 0) as comm_assignments,
            COALESCE(lsp.lead_assignments, 0) as lead_assignments
            
        FROM agent_base_metrics abm
        LEFT JOIN destination_specialization ds ON abm.AgentID = ds.AgentID
        LEFT JOIN communication_performance cp ON abm.AgentID = cp.AgentID
        LEFT JOIN lead_source_performance lsp ON abm.AgentID = lsp.AgentID
        LEFT JOIN dept_destination_match ddm ON abm.AgentID = ddm.AgentID
        WHERE abm.total_assignments >= 3  -- Only agents with sufficient history
    ),
    
    -- Final ranking with explanations
    final_ranking AS (
        SELECT 
            AgentID,
            agent_name,
            DepartmentName,
            conversion_rate,
            avg_revenue_per_booking,
            AverageCustomerServiceRating,
            destination_bonus,
            communication_bonus, 
            lead_source_bonus,
            
            -- Calculate total score
            (conversion_score + satisfaction_score + revenue_score + experience_score + 
             destination_bonus + communication_bonus + lead_source_bonus + dept_bonus) as total_score,
            
            -- Generate recommendation reason
            CASE 
                WHEN destination_bonus > 10 AND communication_bonus > 10 THEN 
                    'Excellent track record with ' || p_destination || ' destinations and ' || p_communication_method || ' communication'
                WHEN destination_bonus > 10 THEN 
                    'High success rate with ' || p_destination || ' bookings (' || ROUND(destination_bonus/0.3, 1) || '% conversion)'
                WHEN communication_bonus > 10 THEN 
                    'Strong performance with ' || p_communication_method || ' customers'
                WHEN AverageCustomerServiceRating >= 4.5 THEN 
                    'Top-rated agent (Rating: ' || AverageCustomerServiceRating || '/5.0) with strong overall performance'
                WHEN conversion_rate >= 70 THEN 
                    'High conversion rate (' || ROUND(conversion_rate, 1) || '%) across all bookings'
                ELSE 
                    'Solid overall performance with good customer ratings'
            END as recommendation_reason
            
        FROM agent_scores
    )
    
    -- Return ranked results
    SELECT 
        ROW_NUMBER() OVER (ORDER BY total_score DESC, AverageCustomerServiceRating DESC) as rank_position,
        AgentID::INT,
        agent_name::VARCHAR(100),
        DepartmentName::VARCHAR(50),
        ROUND(total_score, 2) as total_score,
        ROUND(conversion_rate, 2) as conversion_rate,
        ROUND(avg_revenue_per_booking, 2) as avg_revenue,
        AverageCustomerServiceRating,
        ROUND(destination_bonus, 2) as specialization_bonus,
        ROUND(communication_bonus, 2) as communication_bonus,
        ROUND(lead_source_bonus, 2) as lead_source_bonus,
        recommendation_reason::VARCHAR(500)
    FROM final_ranking
    ORDER BY total_score DESC, AverageCustomerServiceRating DESC
    LIMIT 10;  -- Return top 10 agents
    
END;
$$ LANGUAGE plpgsql;

-- ==========================================
-- SIMPLIFIED VERSION FOR SQLITE/TESTING
-- ==========================================

-- Since SQLite doesn't support stored procedures, here's the equivalent query:
WITH 
agent_base_metrics AS (
    SELECT 
        sta.AgentID,
        sta.FirstName || ' ' || sta.LastName as agent_name,
        sta.DepartmentName,
        sta.AverageCustomerServiceRating,
        sta.YearsOfService,
        COUNT(ah.AssignmentID) as total_assignments,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
        COALESCE(
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / 
            NULLIF(COUNT(ah.AssignmentID), 0), 
            0
        ) as conversion_rate,
        COALESCE(
            AVG(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue END), 
            0
        ) as avg_revenue_per_booking
    FROM space_travel_agents sta
    LEFT JOIN assignment_history ah ON sta.AgentID = ah.AgentID
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    GROUP BY sta.AgentID, sta.FirstName, sta.LastName, sta.DepartmentName, 
             sta.AverageCustomerServiceRating, sta.YearsOfService
),

-- Scoring with parameterized inputs (replace these values with actual customer data)
agent_scores AS (
    SELECT 
        abm.*,
        -- Base scoring (0-100 scale)
        (abm.conversion_rate * 0.4) as conversion_score,
        (abm.AverageCustomerServiceRating / 5.0 * 100 * 0.25) as satisfaction_score,
        (CASE 
            WHEN abm.avg_revenue_per_booking > 0 THEN 
                (abm.avg_revenue_per_booking / 200000.0 * 100 * 0.25)
            ELSE 0 
        END) as revenue_score,
        (abm.YearsOfService / 20.0 * 100 * 0.1) as experience_score
    FROM agent_base_metrics abm
    WHERE abm.total_assignments >= 2  -- Lowered for test data
)

-- Final results with example customer: Mars destination, Phone Call, Organic lead
SELECT 
    ROW_NUMBER() OVER (ORDER BY 
        (conversion_score + satisfaction_score + revenue_score + experience_score) DESC, 
        AverageCustomerServiceRating DESC
    ) as rank_position,
    AgentID,
    agent_name,
    DepartmentName,
    ROUND(conversion_score + satisfaction_score + revenue_score + experience_score, 2) as total_score,
    ROUND(conversion_rate, 2) as conversion_rate,
    ROUND(avg_revenue_per_booking, 2) as avg_revenue,
    AverageCustomerServiceRating,
    total_assignments,
    confirmed_bookings,
    CASE 
        WHEN conversion_rate >= 70 THEN 'High conversion rate (' || ROUND(conversion_rate, 1) || '%)'
        WHEN AverageCustomerServiceRating >= 4.5 THEN 'Top customer rating (' || AverageCustomerServiceRating || '/5.0)'
        WHEN avg_revenue_per_booking >= 160000 THEN 'High revenue per booking'
        ELSE 'Solid overall performance'
    END as recommendation_reason
FROM agent_scores
ORDER BY total_score DESC;

